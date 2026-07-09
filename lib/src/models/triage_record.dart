import 'package:hive/hive.dart';

/// Transport status of the patient, chosen by the paramedic.
enum TriageStatus { pending, inTransit }

extension TriageStatusLabel on TriageStatus {
  String get label => switch (this) {
        TriageStatus.pending => 'Pending',
        TriageStatus.inTransit => 'In-Transit',
      };
}

/// Where a record sits in the upload pipeline. This is internal bookkeeping
/// for the sync engine and is never edited by the paramedic.
enum SyncState {
  /// Saved locally, waiting for a connection or a free sync slot.
  queued,

  /// Currently being uploaded.
  syncing,

  /// Accepted by the server.
  synced,

  /// Last upload attempt failed; will be retried automatically.
  failed,
}

/// A single triage intake entry.
///
/// Immutable on purpose: every change goes through [copyWith] and back into
/// the store, so the UI, the store and the sync engine never share mutable
/// state.
class TriageRecord {
  const TriageRecord({
    required this.id,
    required this.patientName,
    required this.condition,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.syncState = SyncState.queued,
    this.syncAttempts = 0,
    this.lastError,
  });

  final String id;
  final String patientName;
  final String condition;

  /// 1 (absolute critical / life-threatening) to 5 (minor).
  final int priority;

  final TriageStatus status;
  final DateTime createdAt;
  final SyncState syncState;
  final int syncAttempts;
  final String? lastError;

  bool get isCritical => priority <= 2;
  bool get needsSync => syncState != SyncState.synced;

  TriageRecord copyWith({
    SyncState? syncState,
    int? syncAttempts,
    String? lastError,
    bool clearError = false,
  }) {
    return TriageRecord(
      id: id,
      patientName: patientName,
      condition: condition,
      priority: priority,
      status: status,
      createdAt: createdAt,
      syncState: syncState ?? this.syncState,
      syncAttempts: syncAttempts ?? this.syncAttempts,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'patientName': patientName,
        'condition': condition,
        'priority': priority,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      other is TriageRecord &&
      other.id == id &&
      other.patientName == patientName &&
      other.condition == condition &&
      other.priority == priority &&
      other.status == status &&
      other.createdAt == createdAt &&
      other.syncState == syncState &&
      other.syncAttempts == syncAttempts &&
      other.lastError == lastError;

  @override
  int get hashCode => Object.hash(id, patientName, condition, priority, status,
      createdAt, syncState, syncAttempts, lastError);

  @override
  String toString() =>
      'TriageRecord($id, $patientName, P$priority, ${status.name}, ${syncState.name})';
}

/// Hand-written Hive adapter. The model is small enough that codegen
/// (hive_generator + build_runner) would add more moving parts than it saves.
class TriageRecordAdapter extends TypeAdapter<TriageRecord> {
  @override
  final int typeId = 1;

  @override
  TriageRecord read(BinaryReader reader) {
    return TriageRecord(
      id: reader.readString(),
      patientName: reader.readString(),
      condition: reader.readString(),
      priority: reader.readInt(),
      status: TriageStatus.values[reader.readInt()],
      createdAt: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      syncState: SyncState.values[reader.readInt()],
      syncAttempts: reader.readInt(),
      lastError: reader.readBool() ? reader.readString() : null,
    );
  }

  @override
  void write(BinaryWriter writer, TriageRecord obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.patientName)
      ..writeString(obj.condition)
      ..writeInt(obj.priority)
      ..writeInt(obj.status.index)
      ..writeInt(obj.createdAt.millisecondsSinceEpoch)
      ..writeInt(obj.syncState.index)
      ..writeInt(obj.syncAttempts)
      ..writeBool(obj.lastError != null);
    if (obj.lastError != null) {
      writer.writeString(obj.lastError!);
    }
  }
}
