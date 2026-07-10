import 'package:flutter/material.dart';

import '../../models/triage_record.dart';
import '../theme.dart';

/// One entry in the intake log: a stock Card + ListTile. The priority
/// avatar carries the hazard colour, and critical cases (P1/P2) get a
/// tinted, outlined card so they stand out while scrolling.
class RecordTile extends StatelessWidget {
  const RecordTile({super.key, required this.record});

  final TriageRecord record;

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(record.priority);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: record.isCritical ? color.withValues(alpha: 0.07) : null,
      shape: record.isCritical
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: color),
            )
          : null,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color,
          foregroundColor: Colors.white,
          child: Text(
            'P${record.priority}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(record.patientName,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${record.condition}\n'
          '${priorityLabel(record.priority)} · ${record.status.label} · ${_time(record.createdAt)}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: _SyncChip(record: record),
      ),
    );
  }

  static String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _SyncChip extends StatelessWidget {
  const _SyncChip({required this.record});

  final TriageRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (IconData icon, Color bg, Color fg, String label, String tooltip) =
        switch (record.syncState) {
      SyncState.queued => (
          Icons.schedule,
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
          'Pending',
          'Saved on device — waiting to upload',
        ),
      SyncState.syncing => (
          Icons.cloud_upload_outlined,
          colors.secondaryContainer,
          colors.onSecondaryContainer,
          'Uploading',
          'Uploading…',
        ),
      SyncState.synced => (
          Icons.cloud_done_outlined,
          const Color(0xFFDCEDC8),
          const Color(0xFF33691E),
          'Submitted',
          'Synced to server',
        ),
      SyncState.failed => (
          Icons.sync_problem,
          colors.errorContainer,
          colors.onErrorContainer,
          'Retrying',
          'Upload failed (attempt ${record.syncAttempts}) — will retry',
        ),
    };

    return Tooltip(
      message: tooltip,
      child: Chip(
        avatar: record.syncState == SyncState.syncing
            ? SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            : Icon(icon, size: 16, color: fg),
        label: Text(label),
        labelStyle: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: fg, fontWeight: FontWeight.w600),
        backgroundColor: bg,
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
