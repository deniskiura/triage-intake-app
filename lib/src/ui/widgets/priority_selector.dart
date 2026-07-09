import 'package:flutter/material.dart';

import '../theme.dart';

/// Five large tap targets in a row, one per priority level, colour-coded by
/// severity. A FormField so it participates in the same validation pass as
/// the text inputs.
class PrioritySelector extends FormField<int> {
  PrioritySelector({
    super.key,
    super.initialValue,
    super.validator,
    super.onSaved,
    ValueChanged<int>? onChanged,
  }) : super(
          builder: (field) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var p = 1; p <= 5; p++) ...[
                      if (p > 1) const SizedBox(width: 8),
                      Expanded(
                        child: _PriorityButton(
                          priority: p,
                          selected: field.value == p,
                          onTap: () {
                            field.didChange(p);
                            onChanged?.call(p);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
                if (field.value != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'P${field.value} — ${priorityLabel(field.value!)}',
                      style: TextStyle(
                        color: priorityColor(field.value!),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (field.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      field.errorText!,
                      style: TextStyle(
                        color: Theme.of(field.context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
}

class _PriorityButton extends StatelessWidget {
  const _PriorityButton({
    required this.priority,
    required this.selected,
    required this.onTap,
  });

  final int priority;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(priority);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Priority $priority, ${priorityLabel(priority)}',
      child: Material(
        color: selected ? color : color.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color, width: selected ? 0 : 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 60,
            child: Center(
              child: Text(
                '$priority',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
