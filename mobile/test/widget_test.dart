import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sideeffect_tracker/main.dart';

import 'fake_backend.dart';

/// Opens "Add medicine", types [name] and presses the dialog's button.
Future<void> addMedicine(WidgetTester tester, String name, {String button = 'Add'}) async {
  await tester.tap(find.text('Add medicine'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, name);
  await tester.tap(find.widgetWithText(FilledButton, button));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Add and delete a medicine', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();

    expect(find.text('No medicines yet'), findsOneWidget);

    await addMedicine(tester, 'Aspirin');
    expect(find.text('Aspirin'), findsOneWidget);
    expect(find.text('3 known side effects'), findsOneWidget); // from the backend

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  testWidgets('Duplicate medicine is rejected', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await addMedicine(tester, 'Aspirin');
    await addMedicine(tester, 'aspirin');
    expect(find.text('This medicine is already in your list'), findsOneWidget);

    // A misspelled name of the same drug is also a duplicate.
    await tester.enterText(find.byType(TextFormField).first, 'asprin');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.text('Already in your list (as aspirin)'), findsOneWidget);
  });

  testWidgets('Week 5: spelling mistake is corrected by the backend', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await addMedicine(tester, 'asprin');
    expect(find.text('Aspirin'), findsOneWidget);
  });

  testWidgets('Week 5: unknown drug is not added', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await addMedicine(tester, 'Parol');
    expect(find.textContaining('Not found in the drug database'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget); // dialog stays open
  });

  testWidgets('Week 5: server offline -> add anyway, marked as not checked', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi(offline: true)));
    await tester.pumpAndSettle();

    await addMedicine(tester, 'Aspirin');
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add anyway'));
    await tester.pumpAndSettle();
    expect(find.text('Aspirin'), findsOneWidget);
    expect(find.text('Not checked yet - tap to check'), findsOneWidget);
  });

  testWidgets('Week 5: medicine details show real side effects', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await addMedicine(tester, 'Aspirin');
    await tester.tap(find.text('Aspirin'));
    await tester.pumpAndSettle();

    expect(find.text('3 known side effects of aspirin (1 common). Source: SIDER 4.1'), findsOneWidget);
    expect(find.text('Nausea'), findsOneWidget);
    expect(find.text('infrequent'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'dizz');
    await tester.pump();
    expect(find.text('Nausea'), findsNothing);
    expect(find.text('Dizziness'), findsOneWidget);
  });

  testWidgets('Write and save a diary note', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('Past notes (0)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'I feel dizzy');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Past notes (1)'), findsOneWidget);
    expect(find.text('I feel dizzy'), findsOneWidget);
  });

  testWidgets('Report uses the medicines and only warns for a red flag', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();
    await addMedicine(tester, 'Aspirin');

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Example note, your medicines'), findsOneWidget);
    expect(find.text('Medicines: aspirin'), findsOneWidget);
    // Adding a medicine must NOT end in "see a doctor" (bug of the demo).
    expect(find.text('See a doctor now'), findsNothing);
    // Dizziness is "infrequent" for aspirin in the fake backend -> rare.
    expect(find.text('A rare side effect was found: tell your doctor or pharmacist.'),
        findsOneWidget);

    // The red-flag example is only shown when turned on.
    await tester.tap(find.text('Add a red-flag example (chest pain)'));
    await tester.pumpAndSettle();
    expect(find.text('Warning sign found: please see a doctor today.'), findsOneWidget);
    expect(find.text('See a doctor now'), findsOneWidget);

    await tester.tap(find.byTooltip('Alert rules'));
    await tester.pumpAndSettle();
    expect(find.text('Alert rules'), findsWidgets);
  });

  testWidgets('Report falls back to example data without a server', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi(offline: true)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Example data (no server)'), findsOneWidget);
    expect(find.text('See a doctor now'), findsNothing);
    await tester.scrollUntilVisible(find.text('Common side effect'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Common side effect'), findsOneWidget);
  });
}
