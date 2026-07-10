import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../sync/sync_engine.dart';

/// Slim strip under the app bar reporting what the sync queue is doing.
/// Renders nothing at all when everything is synced — no news is good news.
class SyncStatusStrip extends ConsumerWidget {
  const SyncStatusStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state =
        ref.watch(syncStateProvider).value ?? SyncEngineState.initial;
    final colors = Theme.of(context).colorScheme;

    if (state.phase == SyncPhase.idle) return const SizedBox.shrink();

    final (Color bg, Color fg, IconData icon, String text) = switch (
        state.phase) {
      SyncPhase.offline => (
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
          Icons.cloud_off,
          state.pendingCount == 0
              ? 'Offline — new records will be saved on this device'
              : 'Offline — ${state.pendingCount} record(s) saved, will upload automatically',
        ),
      SyncPhase.syncing => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
          Icons.cloud_upload_outlined,
          'Uploading ${state.pendingCount} record(s)…',
        ),
      SyncPhase.waitingToRetry when state.failedCount > 0 => (
          colors.errorContainer,
          colors.onErrorContainer,
          Icons.sync_problem,
          '${state.failedCount} upload(s) failed — retrying shortly',
        ),
      SyncPhase.waitingToRetry || SyncPhase.idle => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
          Icons.schedule,
          '${state.pendingCount} record(s) waiting to upload',
        ),
    };

    return Material(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            if (state.phase == SyncPhase.syncing)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            else
              Icon(icon, size: 18, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
