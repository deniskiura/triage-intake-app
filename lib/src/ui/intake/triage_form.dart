import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/triage_record.dart';
import '../../state/providers.dart';
import '../../sync/sync_engine.dart';
import '../../utils/validators.dart';
import '../theme.dart';

/// The intake form, shown inside the bottom sheet. Owns only view state
/// (controllers and selections); everything after "Submit" is handed to
/// [TriageSubmitter].
class TriageForm extends ConsumerStatefulWidget {
  const TriageForm({super.key});

  @override
  ConsumerState<TriageForm> createState() => _TriageFormState();
}

class _TriageFormState extends ConsumerState<TriageForm> {
  final _formKey = GlobalKey<FormState>();
  final _priorityKey = GlobalKey<FormFieldState<int>>();
  final _nameController = TextEditingController();
  final _conditionController = TextEditingController();
  TriageStatus _status = TriageStatus.pending;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _conditionController.dispose();
    super.dispose();
  }

  Future<void> _submit(int priority) async {
    setState(() => _saving = true);
    try {
      // This await is a local disk write — milliseconds, even in airplane
      // mode. The network never gets a chance to block the paramedic.
      await ref.read(triageSubmitterProvider).submit(
            patientName: _nameController.text,
            condition: _conditionController.text,
            priority: priority,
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
        content: Text(offline
            ? 'Saved on device — will upload when back online'
            : 'Record saved — uploading'),
      ));

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Patient details',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: validatePatientName,
            decoration: const InputDecoration(
              labelText: 'Patient name',
              border: OutlineInputBorder(),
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
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.medical_information_outlined),
            ),
          ),
          const SizedBox(height: 16),
          Text('Priority', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          FormField<int>(
            key: _priorityKey,
            validator: validatePriority,
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var p = 1; p <= 5; p++)
                      ChoiceChip(
                        label: Text('P$p · ${priorityLabel(p)}'),
                        selected: field.value == p,
                        selectedColor: priorityColor(p),
                        labelStyle: TextStyle(
                          color: field.value == p
                              ? Colors.white
                              : priorityColor(p),
                          fontWeight: FontWeight.w600,
                        ),
                        checkmarkColor: Colors.white,
                        side: BorderSide(color: priorityColor(p)),
                        onSelected: (_) => field.didChange(p),
                      ),
                  ],
                ),
                if (field.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      field.errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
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
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving
                  ? null
                  : () {
                      if (!_formKey.currentState!.validate()) return;
                      _submit(_priorityKey.currentState!.value!);
                    },
              icon: const Icon(Icons.send),
              label: Text(_saving ? 'Saving…' : 'Submit triage record'),
            ),
          ),
        ],
      ),
    );
  }
}
