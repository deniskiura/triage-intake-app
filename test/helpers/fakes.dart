import 'dart:async';
import 'dart:collection';

import 'package:triage_intake_app/src/data/connectivity_service.dart';
import 'package:triage_intake_app/src/data/triage_api.dart';
import 'package:triage_intake_app/src/data/triage_store.dart';
import 'package:triage_intake_app/src/models/triage_record.dart';

/// In-memory drop-in for the Hive store. Because everything upstream depends
/// on the TriageStore interface, the engine and the widgets can't tell the
/// difference.
class InMemoryTriageStore implements TriageStore {
  final _records = <String, TriageRecord>{};
  final _changes = StreamController<List<TriageRecord>>.broadcast();

  @override
  Future<void> save(TriageRecord record) async {
    _records[record.id] = record;
    _changes.add(all());
  }

  @override
  List<TriageRecord> all() {
    final list = _records.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  List<TriageRecord> pendingSync() {
    final list = _records.values.where((r) => r.needsSync).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  @override
  Stream<List<TriageRecord>> watchAll() async* {
    yield all();
    yield* _changes.stream;
  }

  TriageRecord? byId(String id) => _records[id];
}

/// Scriptable connectivity: tests flip [goOnline]/[goOffline] to simulate
/// airplane mode.
class FakeConnectivity implements ConnectivityService {
  FakeConnectivity({this.online = true});

  bool online;
  final _changes = StreamController<bool>.broadcast();

  @override
  Stream<bool> get onlineChanges => _changes.stream;

  @override
  Future<bool> get isOnline async => online;

  void goOnline() {
    online = true;
    _changes.add(true);
  }

  void goOffline() {
    online = false;
    _changes.add(false);
  }
}

/// Records every successful submission and can be told to fail upcoming
/// calls with specific errors.
class FakeTriageApi implements TriageApi {
  final submitted = <TriageRecord>[];
  final _scriptedErrors = Queue<Object>();
  Duration latency = Duration.zero;

  void failNextWith(Object error) => _scriptedErrors.add(error);

  @override
  Future<void> submitTriage(TriageRecord record) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    if (_scriptedErrors.isNotEmpty) {
      throw _scriptedErrors.removeFirst();
    }
    submitted.add(record);
  }
}

/// Shorthand for building records in tests. [minute] doubles as the
/// created-at ordering key.
TriageRecord makeRecord(
  String id, {
  int minute = 0,
  int priority = 3,
  SyncState syncState = SyncState.queued,
  int syncAttempts = 0,
}) {
  return TriageRecord(
    id: id,
    patientName: 'Patient $id',
    condition: 'Condition for $id',
    priority: priority,
    status: TriageStatus.pending,
    createdAt: DateTime(2026, 1, 1, 10, minute),
    syncState: syncState,
    syncAttempts: syncAttempts,
  );
}
