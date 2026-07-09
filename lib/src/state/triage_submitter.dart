import 'package:uuid/uuid.dart';

import '../data/triage_store.dart';
import '../models/triage_record.dart';
import '../sync/sync_engine.dart';

/// The submit path. Deliberately boring:
///
///  1. build the record
///  2. persist it locally — this await is the only thing "Submit" waits for
///  3. nudge the sync engine and return immediately
///
/// Whether the device is online never enters into it. The record is safe the
/// moment step 2 completes; delivery is the engine's problem.
class TriageSubmitter {
  TriageSubmitter({
    required this.store,
    required this.engine,
    this.uuid = const Uuid(),
  });

  final TriageStore store;
  final SyncEngine engine;
  final Uuid uuid;

  Future<TriageRecord> submit({
    required String patientName,
    required String condition,
    required int priority,
    required TriageStatus status,
  }) async {
    final record = TriageRecord(
      id: uuid.v4(),
      patientName: patientName.trim(),
      condition: condition.trim(),
      priority: priority,
      status: status,
      createdAt: DateTime.now(),
    );
    await store.save(record);
    engine.recordEnqueued();
    return record;
  }
}
