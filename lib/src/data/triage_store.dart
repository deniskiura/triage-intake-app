import 'package:hive/hive.dart';

import '../models/triage_record.dart';

/// Local persistence for triage records.
///
/// The rest of the app only ever talks to this interface — the UI and the
/// sync engine have no idea Hive exists, which also makes them trivial to
/// test with an in-memory fake.
abstract class TriageStore {
  /// Insert or update a record. Must complete before "Submit" is considered
  /// done: the local write IS the source of truth.
  Future<void> save(TriageRecord record);

  /// Every record, newest first (for the on-screen log).
  List<TriageRecord> all();

  /// Records still owed to the server, oldest first (FIFO upload order).
  List<TriageRecord> pendingSync();

  /// Emits the full record list immediately on listen and again after every
  /// change.
  Stream<List<TriageRecord>> watchAll();
}

class HiveTriageStore implements TriageStore {
  HiveTriageStore(this._box);

  static const boxName = 'triage_records';

  final Box<TriageRecord> _box;

  /// Opens (and lazily creates) the underlying box. Call once at startup,
  /// after Hive itself has been initialised and the adapter registered.
  static Future<HiveTriageStore> open() async {
    final box = await Hive.openBox<TriageRecord>(boxName);
    return HiveTriageStore(box);
  }

  @override
  Future<void> save(TriageRecord record) => _box.put(record.id, record);

  @override
  List<TriageRecord> all() {
    final records = _box.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return records;
  }

  @override
  List<TriageRecord> pendingSync() {
    final records = _box.values.where((r) => r.needsSync).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return records;
  }

  @override
  Stream<List<TriageRecord>> watchAll() async* {
    yield all();
    await for (final _ in _box.watch()) {
      yield all();
    }
  }
}
