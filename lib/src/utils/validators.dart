/// Form validation rules, kept as pure functions so they can be unit-tested
/// without spinning up any widgets.
library;

String? validatePatientName(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'Patient name is required';
  if (trimmed.length < 2) return 'Name looks too short';
  return null;
}

String? validateCondition(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'Describe the condition';
  return null;
}

String? validatePriority(int? value) {
  if (value == null) return 'Select a priority level';
  if (value < 1 || value > 5) return 'Priority must be between 1 and 5';
  return null;
}
