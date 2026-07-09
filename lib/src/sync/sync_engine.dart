import 'dart:async';
import 'dart:math';

import '../data/connectivity_service.dart';
import '../data/triage_api.dart';
import '../data/triage_store.dart';
import '../models/triage_record.dart';

/// What the engine is doing right now, for the status banner.
enum SyncPhase {
  /// Nothing owed to the server.
  idle,

  /// No network; records are parked locally.
  offline,

  /// Actively uploading.
  syncing,

  /// Online, but the last drain left failed records behind. A retry is
  /// already scheduled.
  waitingToRetry,
}

class SyncEngineState {
  const SyncEngineState({
    required this.phase,
    required this.pendingCount,
    required this.failedCount,
  });

  static const initial =
      SyncEngineState(phase: SyncPhase.idle, pendingCount: 0, failedCount: 0);

  final SyncPhase phase;
  final int pendingCount;
  final int failedCount;

  @override
  bool operator ==(Object other) =>
      other is SyncEngineState &&
      other.phase == phase &&
      other.pendingCount == pendingCount &&
      other.failedCount == failedCount;

  @override
  int get hashCode => Object.hash(phase, pendingCount, failedCount);
}

/// The background sync queue.
///
/// Plain Dart, no Flutter imports: it takes a store, an API and a
/// connectivity feed, and its whole contract is "everything in
/// [TriageStore.pendingSync] eventually reaches the server, oldest first,
/// without user involvement".
///
/// Triggers, in order of how often they fire:
///  * a new record is submitted ([recordEnqueued])
///  * the device comes back online (connectivity stream)
///  * the app returns to the foreground ([appResumed])
///  * a backoff timer after a failed drain
///
/// All of them funnel into [sync], which is re-entrancy-guarded, so it never
/// matters if several triggers fire at once.
class SyncEngine {
  SyncEngine({
    required this.store,
    required this.api,
    required this.connectivity,
    this.retryBaseDelay = const Duration(seconds: 3),
    this.maxRetryDelay = const Duration(seconds: 30),
  });

  final TriageStore store;
  final TriageApi api;
  final ConnectivityService connectivity;

  /// Backoff grows retryBaseDelay * 2^attempts, capped at [maxRetryDelay].
  final Duration retryBaseDelay;
  final Duration maxRetryDelay;

  final _stateController = StreamController<SyncEngineState>.broadcast();
  SyncEngineState _state = SyncEngineState.initial;

  StreamSubscription<bool>? _connectivitySub;
  Timer? _retryTimer;
  bool _draining = false;
  bool _online = true;
  bool _disposed = false;

  SyncEngineState get state => _state;
  Stream<SyncEngineState> get states => _stateController.stream;

  /// Wire up connectivity listening and immediately try to flush anything
  /// left over from a previous run (e.g. the app was killed mid-queue).
  Future<void> start() async {
    // Crash recovery: if the app died mid-upload, records can be stranded in
    // `syncing`. We never got a server response, so put them back in line.
    for (final record in store.pendingSync()) {
      if (record.syncState == SyncState.syncing) {
        await store.save(record.copyWith(syncState: SyncState.queued));
      }
    }

    _online = await connectivity.isOnline;
    _connectivitySub = connectivity.onlineChanges.listen((online) {
      _online = online;
      if (online) {
        // The moment the network is back, drain the queue. This is the
        // airplane-mode-off path.
        sync();
      } else {
        _retryTimer?.cancel();
        _publish();
      }
    });
    _publish();
    if (_online) {
      await sync();
    }
  }

  /// Hook for the form: called right after a record is saved locally.
  void recordEnqueued() => sync();

  /// Hook for the app lifecycle: timers and streams may have been throttled
  /// while backgrounded, so take a fresh look at the queue on resume.
  Future<void> appResumed() async {
    _online = await connectivity.isOnline;
    if (_online) {
      await sync();
    } else {
      _publish();
    }
  }

  /// Drain the queue: upload every pending record, oldest first.
  ///
  /// Safe to call from anywhere, any number of times. Concurrent calls
  /// collapse into the running drain; records submitted mid-drain are picked
  /// up by the next pass of the loop.
  Future<void> sync() async {
    if (_draining || _disposed) return;
    if (!_online) {
      _publish();
      return;
    }

    _draining = true;
    _retryTimer?.cancel();
    try {
      var sawFailure = false;

      // Keep passing over the queue until a pass uploads nothing new, so
      // records that arrive while we're busy are not left behind.
      while (true) {
        final batch = store
            .pendingSync()
            .where((r) => r.syncState != SyncState.failed || !sawFailure)
            .toList();
        final uploadable =
            batch.where((r) => r.syncState != SyncState.syncing).toList();
        if (uploadable.isEmpty || !_online) break;

        for (final record in uploadable) {
          if (!_online || _disposed) break;
          await _transition(record, SyncState.syncing);
          try {
            await api.submitTriage(record);
            await store.save(record.copyWith(
              syncState: SyncState.synced,
              clearError: true,
            ));
          } on OfflineException {
            // We thought we were online but the request never reached the
            // server. Park the record as queued (not failed — nothing is
            // wrong with it) and stop the drain.
            _online = false;
            await _transition(record, SyncState.queued);
            break;
          } catch (e) {
            sawFailure = true;
            await store.save(record.copyWith(
              syncState: SyncState.failed,
              syncAttempts: record.syncAttempts + 1,
              lastError: e.toString(),
            ));
            _publish();
          }
        }

        if (sawFailure || _disposed) break;
      }

      if (!_disposed && _online && store.pendingSync().isNotEmpty) {
        _scheduleRetry();
      }
    } finally {
      _draining = false;
      _publish();
    }
  }

  Future<void> _transition(TriageRecord record, SyncState to) async {
    await store.save(record.copyWith(syncState: to));
    _publish();
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    final failed = store.pendingSync().where((r) => r.syncAttempts > 0);
    final attempts = failed.isEmpty
        ? 1
        : failed.map((r) => r.syncAttempts).reduce(max);
    final delayMs = retryBaseDelay.inMilliseconds * pow(2, min(attempts, 6));
    final delay = Duration(
      milliseconds: min(delayMs.toInt(), maxRetryDelay.inMilliseconds),
    );
    _retryTimer = Timer(delay, sync);
  }

  void _publish() {
    if (_disposed) return;
    final pending = store.pendingSync();
    final failedCount =
        pending.where((r) => r.syncState == SyncState.failed).length;

    final SyncPhase phase;
    if (!_online) {
      phase = SyncPhase.offline;
    } else if (_draining) {
      phase = SyncPhase.syncing;
    } else if (failedCount > 0 || pending.isNotEmpty) {
      phase = SyncPhase.waitingToRetry;
    } else {
      phase = SyncPhase.idle;
    }

    final next = SyncEngineState(
      phase: phase,
      pendingCount: pending.length,
      failedCount: failedCount,
    );
    if (next != _state) {
      _state = next;
      _stateController.add(next);
    }
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _connectivitySub?.cancel();
    _stateController.close();
  }
}
