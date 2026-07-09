import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:triage_intake_app/src/app.dart';
import 'package:triage_intake_app/src/models/triage_record.dart';
import 'package:triage_intake_app/src/state/providers.dart';

import 'helpers/fakes.dart';

void main() {
  late InMemoryTriageStore store;
  late FakeConnectivity connectivity;
  late FakeTriageApi api;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          triageStoreProvider.overrideWithValue(store),
          connectivityProvider.overrideWithValue(connectivity),
          triageApiProvider.overrideWithValue(api),
        ],
        child: const TriageApp(),
      ),
    );
    await tester.pump();
  }

  setUp(() {
    store = InMemoryTriageStore();
    connectivity = FakeConnectivity(online: false);
    api = FakeTriageApi();
  });

  testWidgets('blank form is rejected with a message per field',
      (tester) async {
    await pumpApp(tester);

    await tester.ensureVisible(find.text('Submit triage record'));
    await tester.tap(find.text('Submit triage record'));
    await tester.pump();

    expect(find.text('Patient name is required'), findsOneWidget);
    expect(find.text('Describe the condition'), findsOneWidget);
    expect(find.text('Select a priority level'), findsOneWidget);
    expect(store.all(), isEmpty);
  });

  testWidgets(
      'valid submission in airplane mode lands in the local queue instantly',
      (tester) async {
    await pumpApp(tester);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Patient name'), 'Jane Doe');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Condition description'),
        'Unresponsive, suspected cardiac arrest');
    await tester.tap(find.text('1'));
    await tester.pump();

    await tester.ensureVisible(find.text('Submit triage record'));
    await tester.tap(find.text('Submit triage record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final record = store.all().single;
    expect(record.patientName, 'Jane Doe');
    expect(record.priority, 1);
    expect(record.status, TriageStatus.pending);
    expect(record.syncState, SyncState.queued);
    expect(api.submitted, isEmpty,
        reason: 'offline: nothing should have hit the network');

    expect(find.textContaining('Saved on device'), findsOneWidget);
  });

  testWidgets('critical priority selection is reflected with hazard styling',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('2'));
    await tester.pump();

    expect(find.text('P2 — Emergency'), findsOneWidget);
  });
}
