import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/triage_record.dart';
import '../state/providers.dart';
import '../sync/sync_engine.dart';
import '../utils/validators.dart';
import 'widgets/priority_selector.dart';

/// The intake form. Owns only view state (text controllers, current
/// selections); everything after "Submit" is handed to [TriageSubmitter].
class TriageForm extends ConsumerStatefulWidget {
  const TriageForm({super.key});

  @override
  ConsumerState<TriageForm> createState() => _TriageFormState();
}

class _TriageFormState extends ConsumerState<TriageForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _conditionController = TextEditingController();
  final _priorityKey = GlobalKey<FormFieldState<int>>();
  TriageStatus _status = TriageStatus.pending;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _conditionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      // This await is a local disk write — milliseconds, even in airplane
      // mode. The network never gets a chance to block the paramedic.
      await ref.read(triageSubmitterProvider).submit(
            patientName: _nameController.text,
            condition: _conditionController.text,
            priority: _priorityKey.currentState!.value!,
            status: _status,
          );
    } finally {
      if (mounted) setState(() => _saving = false);
    }

    if (!mounted) return;

    final offline =
        ref.read(syncEngineProvider).state.phase == SyncPhase.offline;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            offline ? const Color(0xFF546E7A) : const Color(0xFF2E7D32),
        content: Text(offline
            ? 'Saved on device — will upload when back online'
            : 'Record saved — uploading'),
      ));

    _formKey.currentState!.reset();
    _nameController.clear();
    _conditionController.clear();
    setState(() => _status = TriageStatus.pending);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: validatePatientName,
            decoration: const InputDecoration(
              labelText: 'Patient name',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _conditionController,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 4,
            validator: validateCondition,
            decoration: const InputDecoration(
              labelText: 'Condition description',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.medical_information_outlined),
            ),
          ),
          const SizedBox(height: 16),
          Text('Priority', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          PrioritySelector(
            key: _priorityKey,
            validator: validatePriority,
          ),
          const SizedBox(height: 16),
          Text('Status', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<TriageStatus>(
            segments: const [
              ButtonSegment(
                value: TriageStatus.pending,
                label: Text('Pending'),
                icon: Icon(Icons.hourglass_top),
              ),
              ButtonSegment(
                value: TriageStatus.inTransit,
                label: Text('In-Transit'),
                icon: Icon(Icons.emergency),
              ),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() => _status = s.first),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.send),
            label: Text(_saving ? 'Saving…' : 'Submit triage record'),
          ),
        ],
      ),
    );
  }
}
