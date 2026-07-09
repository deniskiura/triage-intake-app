import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:triage_intake_app/src/data/triage_store.dart';
import 'package:triage_intake_app/src/models/triage_record.dart';

import 'helpers/fakes.dart';

void main() {
  group('copyWith', () {
    test('only touches sync bookkeeping, never patient data', () {
      final original = makeRecord('a', priority: 1);
      final updated = original.copyWith(
        syncState: SyncState.failed,
        syncAttempts: 3,
        lastError: 'boom',
      );

      expect(updated.patientName, original.patientName);
      expect(updated.condition, original.condition);
      expect(updated.priority, 1);
      expect(updated.createdAt, original.createdAt);
      expect(updated.syncState, SyncState.failed);
      expect(updated.syncAttempts, 3);
      expect(updated.lastError, 'boom');
    });

    test('clearError wipes a stale error message', () {
      final failed = makeRecord('a').copyWith(lastError: 'boom');
      final recovered =
          failed.copyWith(syncState: SyncState.synced, clearError: true);
      expect(recovered.lastError, isNull);
    });
  });

  group('HiveTriageStore', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('triage_store_test');
      Hive.init(dir.path);
      if (!Hive.isAdapterRegistered(1)) {
        Hive.registerAdapter(TriageRecordAdapter());
      }
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('a record survives write, close and reopen from disk', () async {
      final store = await HiveTriageStore.open();
      final record = makeRecord(
        'a',
        priority: 1,
        syncState: SyncState.failed,
      ).copyWith(syncAttempts: 2, lastError: 'HTTP 500');
      await store.save(record);

      await Hive.close();
      Hive.init(dir.path);

      final reopened = await HiveTriageStore.open();
      expect(reopened.all().single, record);
    });

    test('a record with no error round-trips too', () async {
      final store = await HiveTriageStore.open();
      final record = makeRecord('b', priority: 5);
      await store.save(record);

      await Hive.close();
      Hive.init(dir.path);

      final reopened = await HiveTriageStore.open();
      expect(reopened.all().single, record);
      expect(reopened.all().single.lastError, isNull);
    });

    test('all() is newest-first, pendingSync() is oldest-first and skips synced',
        () async {
      final store = await HiveTriageStore.open();
      await store.save(makeRecord('old', minute: 1));
      await store.save(makeRecord('done', minute: 2, syncState: SyncState.synced));
      await store.save(makeRecord('new', minute: 3));

      expect(store.all().map((r) => r.id), ['new', 'done', 'old']);
      expect(store.pendingSync().map((r) => r.id), ['old', 'new']);
    });
  });
}
