import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/connectivity_service.dart';
import '../data/triage_api.dart';
import '../data/triage_store.dart';
import '../models/triage_record.dart';
import '../sync/sync_engine.dart';
import 'triage_submitter.dart';

/// Overridden with the opened Hive store in main() (and with an in-memory
/// fake in widget tests). Nothing below this line knows which one it got.
final triageStoreProvider = Provider<TriageStore>(
  (ref) => throw StateError('triageStoreProvider must be overridden at startup'),
);

final triageApiProvider = Provider<TriageApi>((ref) => MockTriageApi());

final connectivityProvider =
    Provider<ConnectivityService>((ref) => PluginConnectivityService());

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    store: ref.watch(triageStoreProvider),
    api: ref.watch(triageApiProvider),
    connectivity: ref.watch(connectivityProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

/// Live sync status for the banner. Replays the current state on listen so
/// the UI never renders a stale default.
final syncStateProvider = StreamProvider<SyncEngineState>((ref) async* {
  final engine = ref.watch(syncEngineProvider);
  yield engine.state;
  yield* engine.states;
});

/// Every stored record, newest first, re-emitted on any change.
final recordsProvider = StreamProvider<List<TriageRecord>>(
  (ref) => ref.watch(triageStoreProvider).watchAll(),
);

final triageSubmitterProvider = Provider<TriageSubmitter>(
  (ref) => TriageSubmitter(
    store: ref.watch(triageStoreProvider),
    engine: ref.watch(syncEngineProvider),
  ),
);

/// Demo aid: when on, the mock API fails half its calls so reviewers can
/// watch the retry/backoff path without editing code.
class ChaosMode extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() {
    state = !state;
    final api = ref.read(triageApiProvider);
    if (api is MockTriageApi) {
      api.failureRate = state ? 0.5 : 0.0;
    }
  }
}

final chaosModeProvider = NotifierProvider<ChaosMode, bool>(ChaosMode.new);
