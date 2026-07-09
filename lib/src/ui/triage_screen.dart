import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';
import 'triage_form.dart';
import 'widgets/record_tile.dart';
import 'widgets/sync_status_banner.dart';

/// The single screen of the app: sync banner, intake form, and the log of
/// captured records underneath.
class TriageScreen extends ConsumerWidget {
  const TriageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(recordsProvider).value ?? const [];
    final chaos = ref.watch(chaosModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Triage Intake'),
        actions: [
          // Demo aid: makes the mock server fail ~half its calls so the
          // retry path can be shown live. Not part of the paramedic flow.
          IconButton(
            tooltip: chaos
                ? 'Chaos mode ON — mock server failing randomly'
                : 'Chaos mode OFF — mock server healthy',
            icon: Icon(
              chaos ? Icons.bug_report : Icons.bug_report_outlined,
              color: chaos ? const Color(0xFFC62828) : null,
            ),
            onPressed: () => ref.read(chaosModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: ListView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: TriageForm(),
                ),
                if (records.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text(
                      'INTAKE LOG (${records.length})',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            letterSpacing: 1.2,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  for (final record in records)
                    RecordTile(key: ValueKey(record.id), record: record),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
