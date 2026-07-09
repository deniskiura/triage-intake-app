import 'package:flutter_test/flutter_test.dart';
import 'package:triage_intake_app/src/data/triage_api.dart';
import 'package:triage_intake_app/src/models/triage_record.dart';
import 'package:triage_intake_app/src/sync/sync_engine.dart';

import 'helpers/fakes.dart';

void main() {
  late InMemoryTriageStore store;
  late FakeTriageApi api;
  late FakeConnectivity connectivity;
  late SyncEngine engine;

  SyncEngine buildEngine() => SyncEngine(
        store: store,
        api: api,
        connectivity: connectivity,
        retryBaseDelay: const Duration(milliseconds: 10),
        maxRetryDelay: const Duration(milliseconds: 40),
      );

  setUp(() {
    store = InMemoryTriageStore();
    api = FakeTriageApi();
    connectivity = FakeConnectivity();
  });

  tearDown(() => engine.dispose());

  // Let queued microtasks and short timers run.
  Future<void> settle([int ms = 50]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  test('records submitted while offline stay queued locally, nothing is sent',
      () async {
    connectivity = FakeConnectivity(online: false);
    engine = buildEngine();
    await engine.start();

    await store.save(makeRecord('a'));
    engine.recordEnqueued();
    await settle();

    expect(api.submitted, isEmpty);
    expect(store.byId('a')!.syncState, SyncState.queued);
    expect(engine.state.phase, SyncPhase.offline);
    expect(engine.state.pendingCount, 1);
  });

  test('queue drains automatically when connectivity is restored', () async {
    connectivity = FakeConnectivity(online: false);
    engine = buildEngine();
    await engine.start();

    await store.save(makeRecord('a', minute: 1));
    await store.save(makeRecord('b', minute: 2));
    engine.recordEnqueued();
    await settle();
    expect(api.submitted, isEmpty);

    connectivity.goOnline();
    await settle();

    expect(api.submitted.map((r) => r.id), ['a', 'b']);
    expect(store.byId('a')!.syncState, SyncState.synced);
    expect(store.byId('b')!.syncState, SyncState.synced);
    expect(engine.state.phase, SyncPhase.idle);
    expect(engine.state.pendingCount, 0);
  });

  test('uploads happen oldest-first (FIFO)', () async {
    engine = buildEngine();
    await engine.start();

    // Saved out of chronological order on purpose.
    await store.save(makeRecord('newest', minute: 30));
    await store.save(makeRecord('oldest', minute: 10));
    await store.save(makeRecord('middle', minute: 20));
    await engine.sync();

    expect(api.submitted.map((r) => r.id), ['oldest', 'middle', 'newest']);
  });

  test('server failure marks the record failed and backoff retries it',
      () async {
    engine = buildEngine();
    await engine.start();

    api.failNextWith(const ApiException('Simulated server error (HTTP 500)'));
    await store.save(makeRecord('a'));
    await engine.sync();

    final afterFailure = store.byId('a')!;
    expect(afterFailure.syncState, SyncState.failed);
    expect(afterFailure.syncAttempts, 1);
    expect(afterFailure.lastError, contains('500'));

    // The engine scheduled its own retry; wait for backoff to elapse.
    await settle(200);

    expect(store.byId('a')!.syncState, SyncState.synced);
    expect(api.submitted.map((r) => r.id), ['a']);
    expect(engine.state.phase, SyncPhase.idle);
  });

  test('a network drop mid-upload requeues the record without blame',
      () async {
    engine = buildEngine();
    await engine.start();

    api.failNextWith(const OfflineException());
    await store.save(makeRecord('a'));
    await engine.sync();

    final record = store.byId('a')!;
    expect(record.syncState, SyncState.queued,
        reason: 'network problems are not the record\'s fault');
    expect(record.syncAttempts, 0);
    expect(engine.state.phase, SyncPhase.offline);

    connectivity.goOnline();
    await settle();
    expect(store.byId('a')!.syncState, SyncState.synced);
  });

  test('concurrent sync triggers collapse into one drain (no double upload)',
      () async {
    engine = buildEngine();
    await engine.start();

    api.latency = const Duration(milliseconds: 30);
    await store.save(makeRecord('a'));

    await Future.wait([engine.sync(), engine.sync(), engine.sync()]);
    await settle();

    expect(api.submitted.length, 1);
  });

  test('records stranded in "syncing" by a crash are recovered on start',
      () async {
    await store.save(makeRecord('a', syncState: SyncState.syncing));

    engine = buildEngine();
    await engine.start();
    await settle();

    expect(store.byId('a')!.syncState, SyncState.synced);
    expect(api.submitted.map((r) => r.id), ['a']);
  });

  test('one bad record does not block the rest of the queue', () async {
    engine = buildEngine();
    await engine.start();

    api.failNextWith(const ApiException('boom'));
    await store.save(makeRecord('bad', minute: 1));
    await store.save(makeRecord('good', minute: 2));
    await engine.sync();

    expect(api.submitted.map((r) => r.id), ['good']);
    expect(store.byId('bad')!.syncState, SyncState.failed);
    expect(store.byId('good')!.syncState, SyncState.synced);
  });

  test('records submitted mid-drain are picked up in the same drain',
      () async {
    engine = buildEngine();
    await engine.start();

    api.latency = const Duration(milliseconds: 20);
    await store.save(makeRecord('first', minute: 1));
    final drain = engine.sync();

    // Arrives while 'first' is still uploading.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await store.save(makeRecord('second', minute: 2));

    await drain;
    await settle();

    expect(api.submitted.map((r) => r.id), ['first', 'second']);
  });
}
