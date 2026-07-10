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

  Future<void> openIntakeSheet(WidgetTester tester) async {
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemoryTriageStore();
    connectivity = FakeConnectivity(online: false);
    api = FakeTriageApi();
  });

  testWidgets('home screen starts on the (empty) record list with a FAB',
      (tester) async {
    await pumpApp(tester);

    expect(find.text('No patients logged yet'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.text('Submit triage record'), findsNothing,
        reason: 'the form lives in the bottom sheet, not the home screen');
  });

  testWidgets('FAB opens the intake bottom sheet', (tester) async {
    await pumpApp(tester);
    await openIntakeSheet(tester);

    expect(find.text('Patient details'), findsOneWidget);
    expect(find.text('Submit triage record'), findsOneWidget);
  });

  testWidgets('blank form is rejected with a message per field',
      (tester) async {
    await pumpApp(tester);
    await openIntakeSheet(tester);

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
    await openIntakeSheet(tester);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Patient name'), 'Jane Doe');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Condition description'),
        'Unresponsive, suspected cardiac arrest');
    await tester.tap(find.text('P1 · Critical'));
    await tester.pump();

    await tester.ensureVisible(find.text('Submit triage record'));
    await tester.tap(find.text('Submit triage record'));
    await tester.pumpAndSettle();

    final record = store.all().single;
    expect(record.patientName, 'Jane Doe');
    expect(record.priority, 1);
    expect(record.status, TriageStatus.pending);
    expect(record.syncState, SyncState.queued);
    expect(api.submitted, isEmpty,
        reason: 'offline: nothing should have hit the network');

    // Sheet closed, back on the record list, snackbar confirms the save.
    expect(find.text('Submit triage record'), findsNothing);
    expect(find.textContaining('Saved on device'), findsOneWidget);
    expect(find.text('Jane Doe'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget,
        reason: 'the record tile should wear a Pending sync chip');
  });

  testWidgets('priority chips reflect the hazard selection', (tester) async {
    await pumpApp(tester);
    await openIntakeSheet(tester);

    await tester.tap(find.text('P2 · Emergency'));
    await tester.pump();

    final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'P2 · Emergency'));
    expect(chip.selected, isTrue);
  });
}
