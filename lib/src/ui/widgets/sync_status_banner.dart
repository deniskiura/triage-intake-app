import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../sync/sync_engine.dart';

/// Always-visible strip under the app bar telling the paramedic what the
/// sync queue is doing. Never blocks input — it's information, not a modal.
class SyncStatusBanner extends ConsumerWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state =
        ref.watch(syncStateProvider).value ?? SyncEngineState.initial;

    final (color, icon, text) = switch (state.phase) {
      SyncPhase.offline => (
          const Color(0xFF546E7A),
          Icons.cloud_off,
          state.pendingCount == 0
              ? 'Offline — records will be saved on this device'
              : 'Offline — ${state.pendingCount} record(s) saved, will upload automatically',
        ),
      SyncPhase.syncing => (
          const Color(0xFF1565C0),
          Icons.cloud_upload,
          'Uploading ${state.pendingCount} record(s)…',
        ),
      SyncPhase.waitingToRetry => (
          const Color(0xFFE65100),
          Icons.schedule,
          '${state.pendingCount} record(s) pending — retrying shortly',
        ),
      SyncPhase.idle => (
          const Color(0xFF2E7D32),
          Icons.cloud_done,
          'All records synced',
        ),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          if (state.phase == SyncPhase.syncing)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation(Colors.white),
              ),
            )
          else
            Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
