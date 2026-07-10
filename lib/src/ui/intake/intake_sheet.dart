import 'package:flutter/material.dart';

import 'triage_form.dart';

/// Opens the intake form in a modal bottom sheet. Keyboard-aware and
/// scrollable, so it works on small screens with the keyboard up.
Future<void> showIntakeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: TriageForm(),
      ),
    ),
  );
}
