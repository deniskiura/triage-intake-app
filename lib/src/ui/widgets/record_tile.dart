import 'package:flutter/material.dart';

import '../../models/triage_record.dart';
import '../theme.dart';

/// One row in the intake log. The left stripe and priority chip carry the
/// hazard colour; critical cases (P1/P2) also get a tinted background so
/// they jump out when scrolling.
class RecordTile extends StatelessWidget {
  const RecordTile({super.key, required this.record});

  final TriageRecord record;

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(record.priority);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      elevation: record.isCritical ? 2 : 0,
      color: record.isCritical
          ? color.withValues(alpha: 0.08)
          : Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: record.isCritical
            ? BorderSide(color: color, width: 1.5)
            : BorderSide.none,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _PriorityChip(priority: record.priority),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              record.patientName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _SyncBadge(record: record),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        record.condition,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${record.status.label} · ${_time(record.createdAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _PriorityChip extends StatelessWidget {
  const _PriorityChip({required this.priority});

  final int priority;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: priorityColor(priority),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'P$priority',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.record});

  final TriageRecord record;

  @override
  Widget build(BuildContext context) {
    final (icon, color, tooltip) = switch (record.syncState) {
      SyncState.queued => (
          Icons.schedule,
          const Color(0xFF546E7A),
          'Saved on device — waiting to upload',
        ),
      SyncState.syncing => (
          Icons.cloud_upload,
          const Color(0xFF1565C0),
          'Uploading…',
        ),
      SyncState.synced => (
          Icons.cloud_done,
          const Color(0xFF2E7D32),
          'Synced to server',
        ),
      SyncState.failed => (
          Icons.sync_problem,
          const Color(0xFFC62828),
          'Upload failed (attempt ${record.syncAttempts}) — will retry',
        ),
    };

    return Tooltip(
      message: tooltip,
      child: record.syncState == SyncState.syncing
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            )
          : Icon(icon, color: color, size: 20),
    );
  }
}
