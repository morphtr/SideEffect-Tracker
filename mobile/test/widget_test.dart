import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sideeffect_tracker/main.dart';
import 'package:sideeffect_tracker/models/medicine.dart';
import 'package:sideeffect_tracker/screens/report_screen.dart';
import 'package:sideeffect_tracker/services/auth_service.dart';
import 'package:sideeffect_tracker/services/local_storage.dart';

import 'fake_backend.dart';

/// A tall phone screen, so long screens fit without scrolling in tests.
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

/// Taps a tab in the bottom navigation bar.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// Starts the app with a signed-in user and opens [tab].
Future<void> startApp(WidgetTester tester, {bool offline = false, bool gemini = true,
    String tab = 'Medicines'}) async {
  tallScreen(tester);
  await const AuthService().signUp('Test User', 'test@example.com', 'secret1');
  await const LocalStorage().acceptDisclaimer();
  await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi(offline: offline, gemini: gemini)));
  await tester.pumpAndSettle();
  if (tab != 'Home') await openTab(tester, tab);
}

/// Closes the first-start "not medical advice" dialog.
Future<void> acceptDisclaimer(WidgetTester tester) async {
  expect(find.text('Before you start'), findsOneWidget);
  await tester.tap(find.text('I understand'));
  await tester.pumpAndSettle();
}

/// Opens "Add medicine", types [name] and presses the dialog's button.
Future<void> addMedicine(WidgetTester tester, String name, {String button = 'Add'}) async {
  await tester.tap(find.text('Add medicine'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, name);
  await tester.tap(find.widgetWithText(FilledButton, button));
  await tester.pumpAndSettle();
}

/// Diary tab: writes and saves a note.
Future<void> writeNote(WidgetTester tester, String text) async {
  await openTab(tester, 'Diary');
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump();
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ---------------- Sign-in ----------------

  testWidgets('Sign up, sign out and sign in again', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();
    expect(find.text('SideEffect Tracker'), findsOneWidget);

    // Create an account.
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Mustafa Koçum');
    await tester.enterText(fields.at(1), 'mustafa@example.com');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.enterText(fields.at(3), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    await acceptDisclaimer(tester);
    expect(find.textContaining('Mustafa.'), findsOneWidget); // greeting on Home

    // Sign out from the account menu.
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);

    // Wrong password is refused, the right one works.
    await tester.enterText(find.byType(TextFormField).at(0), 'mustafa@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong12');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong e-mail or password.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Before you start'), findsNothing); // only the first time
    expect(find.textContaining('Mustafa.'), findsOneWidget);
  });

  testWidgets('Password is stored only as a hash', (tester) async {
    await const AuthService().signUp('A B', 'a@b.com', 'secret1');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('users'), isNot(contains('secret1')));
  });

  testWidgets('Demo account signs in', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use demo account'));
    await tester.pumpAndSettle();
    await acceptDisclaimer(tester);
    expect(find.textContaining('Demo.'), findsOneWidget);
  });

  testWidgets('Each user has their own medicines', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    expect(find.text('Aspirin'), findsOneWidget);

    await openTab(tester, 'Home');
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use demo account'));
    await tester.pumpAndSettle();
    await acceptDisclaimer(tester);
    await openTab(tester, 'Medicines');
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  // ---------------- Home ----------------

  testWidgets('Home: Mark taken', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await openTab(tester, 'Home');
    expect(find.text('Log a symptom'), findsOneWidget);

    await tester.tap(find.text('Mark taken'));
    await tester.pumpAndSettle();
    expect(find.text('Taken'), findsOneWidget);

    // The Medicines tab shows the same "taken" state.
    await openTab(tester, 'Medicines');
    expect(find.text('Taken today: 1 of 1. Tap a medicine to see its real side effects.'),
        findsOneWidget);
  });

  testWidgets('Diary: body map and intensity are saved with the note', (tester) async {
    await startApp(tester, tab: 'Diary');
    expect(find.byTooltip('Head'), findsNothing); // hidden until "More details"
    await tester.tap(find.text('More details (where, which medicine)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Head'));
    await tester.pumpAndSettle();
    expect(find.text('Area: Head'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'I have a headache');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('3/10'), findsNWidgets(2)); // slider badge + saved note
    expect(find.text('Head'), findsWidgets);
  });

  testWidgets('Report history shows the chart and export buttons', (tester) async {
    await startApp(tester);
    await writeNote(tester, 'I feel dizzy');
    await openTab(tester, 'Report');
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Symptom intensity'), findsOneWidget);
    expect(find.text('Print / Save PDF'), findsOneWidget);
    expect(find.text('Download CSV'), findsOneWidget);
    expect(find.text('Symptom history'), findsOneWidget);
    expect(find.text('Example'), findsNothing); // Week 4 example is only in the demo menu
  });

  // ---------------- Medicines (Weeks 2 and 5) ----------------

  testWidgets('Add and delete a medicine', (tester) async {
    await startApp(tester);
    expect(find.text('No medicines yet'), findsOneWidget);

    await addMedicine(tester, 'Aspirin');
    expect(find.text('Aspirin'), findsOneWidget);
    expect(find.text('3 known side effects'), findsOneWidget); // from the backend

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  testWidgets('Duplicate medicine is rejected', (tester) async {
    await startApp(tester);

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
    await startApp(tester);
    await addMedicine(tester, 'asprin');
    expect(find.text('Aspirin'), findsOneWidget);
  });

  testWidgets('Week 5: unknown drug is not added', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Parol');
    expect(find.textContaining('Not found in the drug database'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget); // dialog stays open
  });

  testWidgets('Week 5: server offline -> add anyway, marked as not checked', (tester) async {
    await startApp(tester, offline: true);

    await addMedicine(tester, 'Aspirin');
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add anyway'));
    await tester.pumpAndSettle();
    expect(find.text('Aspirin'), findsOneWidget);
    expect(find.text('Not checked yet - tap to check'), findsOneWidget);
  });

  testWidgets('Week 5: medicine details show real side effects', (tester) async {
    await startApp(tester);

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

  // ---------------- Diary (Week 3) ----------------

  testWidgets('Write and save a diary note', (tester) async {
    await startApp(tester, tab: 'Diary');
    expect(find.text('Past notes (0)'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'I feel dizzy');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Past notes (1)'), findsOneWidget);
    expect(find.text('I feel dizzy'), findsOneWidget);
  });

  // ---------------- Report: Week 6, the whole team's flow ----------------

  testWidgets('Week 6: note -> Gemini -> SIDER -> report', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await writeNote(tester, 'I feel dizzy and my skin is itchy');

    await tester.tap(find.text('Analyze'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Analysed by Gemini AI'), findsOneWidget);
    expect(find.textContaining('itchy skin'), findsOneWidget); // you wrote: ...
    expect(find.text('Pruritus'), findsWidgets);
    // Dizziness is "infrequent" for aspirin -> rare; no red flag.
    expect(find.text('A rare side effect was found: tell your doctor or pharmacist.'),
        findsOneWidget);
    expect(find.text('See a doctor now'), findsNothing);
    expect(find.text('openFDA: 1234 reports with aspirin'), findsOneWidget);
  });

  testWidgets('Week 6: a red flag in the note -> see a doctor', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await writeNote(tester, 'I had chest pain last night');

    await openTab(tester, 'Report'); // newest note is analysed
    expect(find.text('Warning sign found: please see a doctor today.'), findsOneWidget);
    expect(find.text('See a doctor now'), findsOneWidget);
  });

  testWidgets('Week 6: without Gemini the app uses its offline word list', (tester) async {
    await startApp(tester, gemini: false);
    await addMedicine(tester, 'Aspirin');
    await writeNote(tester, 'No headache today, but I feel dizzy.');

    await tester.tap(find.text('Analyze'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Gemini is not available'), findsOneWidget);
    expect(find.text('Dizziness'), findsWidgets);
    expect(find.textContaining('Headache'), findsNothing); // "No headache" is skipped
  });

  testWidgets('Week 6: report asks for medicines first', (tester) async {
    await startApp(tester);
    await writeNote(tester, 'I feel dizzy');
    await openTab(tester, 'Report');
    expect(find.text('Add your medicines first'), findsOneWidget);
  });

  // ---------------- Report: Week 4 example ----------------

  Future<void> openExample(WidgetTester tester, {bool offline = false}) async {
    tallScreen(tester);
    await const LocalStorage().saveMedicines(
        [Medicine(id: '1', name: 'Aspirin', addedAt: DateTime(2026), matchedDrug: 'aspirin')]);
    await tester.pumpWidget(MaterialApp(
        home: ReportScreen(api: fakeApi(offline: offline), exampleOnly: true)));
    await tester.pumpAndSettle();
  }

  testWidgets('Example report uses the medicines and only warns for a red flag', (tester) async {
    await openExample(tester);
    expect(find.text('Example note, your medicines'), findsOneWidget);
    expect(find.text('Medicines: aspirin'), findsOneWidget);
    expect(find.text('See a doctor now'), findsNothing);
    expect(find.text('A rare side effect was found: tell your doctor or pharmacist.'),
        findsOneWidget);

    await tester.tap(find.text('Add a red-flag example (chest pain)'));
    await tester.pumpAndSettle();
    expect(find.text('Warning sign found: please see a doctor today.'), findsOneWidget);
    expect(find.text('See a doctor now'), findsOneWidget);

    await tester.tap(find.byTooltip('Alert rules'));
    await tester.pumpAndSettle();
    expect(find.text('Alert rules'), findsWidgets);
  });

  testWidgets('Example report falls back to example data without a server', (tester) async {
    await openExample(tester, offline: true);
    expect(find.text('Example data (no server)'), findsOneWidget);
    expect(find.text('See a doctor now'), findsNothing);
    await tester.scrollUntilVisible(find.text('Common side effect'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Common side effect'), findsOneWidget);
  });
}
