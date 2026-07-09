import 'package:flutter/material.dart';

/// Hazard colour-coding for priority levels. P1/P2 use deep red/orange so
/// critical cases are unmissable at a glance; lower priorities cool off
/// through amber into green.
const priorityColors = <int, Color>{
  1: Color(0xFFB71C1C), // deep red — absolute critical
  2: Color(0xFFE65100), // deep orange — emergency
  3: Color(0xFFF9A825), // amber — urgent
  4: Color(0xFF558B2F), // light green — standard
  5: Color(0xFF2E7D32), // green — minor
};

const priorityLabels = <int, String>{
  1: 'Critical',
  2: 'Emergency',
  3: 'Urgent',
  4: 'Standard',
  5: 'Minor',
};

Color priorityColor(int priority) => priorityColors[priority] ?? Colors.grey;
String priorityLabel(int priority) => priorityLabels[priority] ?? 'Unknown';

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: const Color(0xFF00558E),
    brightness: Brightness.light,
  );
  return base.copyWith(
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      filled: true,
    ),
    // Big tap targets: this form is meant to be used with thumbs, gloves and
    // adrenaline.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
