import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:triage_intake_app/src/data/triage_api.dart';

import 'helpers/fakes.dart';

void main() {
  test('succeeds when the failure rate is zero', () async {
    final api = MockTriageApi(latency: Duration.zero);
    await expectLater(api.submitTriage(makeRecord('a')), completes);
  });

  test('always throws ApiException when failure rate is 1.0', () async {
    final api = MockTriageApi(latency: Duration.zero, random: Random(42))
      ..failureRate = 1.0;
    await expectLater(
      api.submitTriage(makeRecord('a')),
      throwsA(isA<ApiException>()),
    );
  });

  test('failure rate is roughly honoured over many calls', () async {
    final api = MockTriageApi(latency: Duration.zero, random: Random(7))
      ..failureRate = 0.5;

    var failures = 0;
    for (var i = 0; i < 200; i++) {
      try {
        await api.submitTriage(makeRecord('r$i'));
      } on ApiException {
        failures++;
      }
    }
    // Seeded RNG, so this is deterministic — the bounds are just sanity.
    expect(failures, inInclusiveRange(60, 140));
  });

  test('simulates network latency before responding', () async {
    final api = MockTriageApi(latency: const Duration(milliseconds: 50));
    final stopwatch = Stopwatch()..start();
    await api.submitTriage(makeRecord('a'));
    stopwatch.stop();
    expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(45));
  });
}
