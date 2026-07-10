import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../intake/intake_sheet.dart';
import 'record_tile.dart';
import 'sync_status_strip.dart';

/// Landing screen: the log of submitted and pending records. New intakes are
/// started from the FAB, which opens the form in a bottom sheet.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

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
              color: chaos ? Theme.of(context).colorScheme.error : null,
            ),
            onPressed: () => ref.read(chaosModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusStrip(),
          Expanded(
            child: records.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 96),
                    itemCount: records.length,
                    itemBuilder: (context, index) => RecordTile(
                      key: ValueKey(records[index].id),
                      record: records[index],
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showIntakeSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('New patient'),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.medical_services_outlined,
              size: 56, color: colors.outline),
          const SizedBox(height: 12),
          Text(
            'No patients logged yet',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Tap “New patient” to log a triage record.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
