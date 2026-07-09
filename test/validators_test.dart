import 'package:flutter_test/flutter_test.dart';
import 'package:triage_intake_app/src/utils/validators.dart';

void main() {
  group('validatePatientName', () {
    test('rejects null, empty and whitespace-only input', () {
      expect(validatePatientName(null), isNotNull);
      expect(validatePatientName(''), isNotNull);
      expect(validatePatientName('   '), isNotNull);
    });

    test('rejects single-character names', () {
      expect(validatePatientName('J'), isNotNull);
    });

    test('accepts a normal name', () {
      expect(validatePatientName('Jane Doe'), isNull);
    });
  });

  group('validateCondition', () {
    test('rejects blank descriptions', () {
      expect(validateCondition(null), isNotNull);
      expect(validateCondition('  '), isNotNull);
    });

    test('accepts a description', () {
      expect(validateCondition('Suspected femur fracture, conscious'), isNull);
    });
  });

  group('validatePriority', () {
    test('rejects no selection', () {
      expect(validatePriority(null), isNotNull);
    });

    test('rejects out-of-range values', () {
      expect(validatePriority(0), isNotNull);
      expect(validatePriority(6), isNotNull);
    });

    test('accepts 1 through 5', () {
      for (var p = 1; p <= 5; p++) {
        expect(validatePriority(p), isNull, reason: 'priority $p');
      }
    });
  });
}
