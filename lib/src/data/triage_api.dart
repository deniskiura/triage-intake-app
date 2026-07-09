import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/triage_record.dart';

/// Thrown when the server rejects or fails a submission (think HTTP 5xx).
/// Network-level problems (no route, timeout) surface as [OfflineException]
/// instead so the sync engine can tell "server said no" apart from
/// "we never reached the server".
class ApiException implements Exception {
  const ApiException(this.message);
  final String message;

  @override
  String toString() => 'ApiException: $message';
}

class OfflineException implements Exception {
  const OfflineException();

  @override
  String toString() => 'OfflineException: no network route to server';
}

/// The remote contract: POST /api/v1/triage.
abstract class TriageApi {
  Future<void> submitTriage(TriageRecord record);
}

/// Stand-in for the real backend, as allowed by the brief.
///
/// Behaves like a slow, flaky server: every call takes [latency]
/// (2 seconds by default) and, when [failureRate] is raised via the in-app
/// "chaos mode" toggle, a share of calls fail with a simulated 500 so the
/// retry path can be demonstrated on demand.
class MockTriageApi implements TriageApi {
  MockTriageApi({
    this.latency = const Duration(seconds: 2),
    Random? random,
  }) : _random = random ?? Random();

  final Duration latency;
  final Random _random;

  /// 0.0 = healthy server, 1.0 = every call fails. Mutable on purpose so the
  /// UI toggle can flip it at runtime.
  double failureRate = 0.0;

  @override
  Future<void> submitTriage(TriageRecord record) async {
    await Future<void>.delayed(latency);
    if (_random.nextDouble() < failureRate) {
      throw const ApiException('Simulated server error (HTTP 500)');
    }
    debugPrint('[MockTriageApi] POST /api/v1/triage -> 201 ${record.toJson()}');
  }
}
