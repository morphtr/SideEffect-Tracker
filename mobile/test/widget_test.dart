import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sideeffect_tracker/main.dart';
import 'package:sideeffect_tracker/logic/health_report.dart';
import 'package:sideeffect_tracker/models/medicine.dart';
import 'package:sideeffect_tracker/models/user_profile.dart';
import 'package:sideeffect_tracker/screens/medicine_detail_screen.dart';
import 'package:sideeffect_tracker/screens/report_screen.dart';
import 'package:sideeffect_tracker/services/auth_service.dart';
import 'package:sideeffect_tracker/services/local_storage.dart';

import 'fake_backend.dart';

/// A tall phone screen, so long screens fit without scrolling in tests.
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 5000);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

/// Taps a tab in the bottom navigation bar.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// Starts the app with a signed-in user and opens [tab].
Future<void> startApp(WidgetTester tester,
    {bool offline = false, bool gemini = true, String tab = 'Medicines'}) async {
  tallScreen(tester);
  await const AuthService().signUp('Test User', 'test@example.com', 'secret1');
  await const LocalStorage().acceptDisclaimer();
  await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi(offline: offline, gemini: gemini)));
  await tester.pumpAndSettle();
  if (tab != 'Medicines') await openTab(tester, tab);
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

/// Diary: chooses symptom buttons, writes an optional description and
/// presses "Save and Analyze" (which opens the report).
Future<void> logSymptom(WidgetTester tester, {List<String> chips = const [], String text = ''}) async {
  await openTab(tester, 'Diary');
  for (final c in chips) {
    await tester.tap(find.widgetWithText(FilterChip, c));
    await tester.pump();
  }
  if (text.isNotEmpty) {
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pump();
  }
  await tester.tap(find.text('Save and Analyze'));
  await tester.pumpAndSettle();
}

Finder rich(String text) => find.textContaining(text, findRichText: true);

/// A fact on a result card: the grey label with its value under it.
Finder fact(String label, String value) => find.ancestor(
      of: find.textContaining(value),
      matching: find.ancestor(of: find.text(label), matching: find.byType(Column)),
    ).first;

/// The big "next step" card on Home, with this title.
Finder nextStep(String title) =>
    find.descendant(of: find.byKey(const ValueKey('next-step')), matching: find.text(title));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ---------------- Sign-in and Demo Mode ----------------

  testWidgets('Sign up, sign out and sign in again', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();
    expect(find.text('SideEffect Tracker'), findsOneWidget);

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
    expect(find.text('No medicines yet'), findsOneWidget);

    await openTab(tester, 'More');
    expect(find.text('Mustafa Koçum'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'mustafa@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong12');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong e-mail or password.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Before you start'), findsNothing); // only the first time
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  testWidgets('Password is stored only as a hash', (tester) async {
    await const AuthService().signUp('A B', 'a@b.com', 'secret1');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('users'), isNot(contains('secret1')));
  });

  testWidgets('Demo Mode has sample data, but no fake test results', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(SideEffectTrackerApp(api: fakeApi()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try Demo Mode'));
    await tester.pumpAndSettle();
    await acceptDisclaimer(tester);

    // The app opens on My Medicines.
    expect(find.text('Demo Mode (sample data)'), findsOneWidget);
    // The sample chest-pain entry gives a safety warning at the top.
    expect(find.text('Important safety warning'), findsOneWidget);
    expect(find.text('2 medicines saved'), findsOneWidget);
    expect(find.text('Aspirin'), findsWidgets);
    expect(find.text('Ibuprofen'), findsWidgets);
    expect(find.text('09:00'), findsWidgets);

    await openTab(tester, 'More');
    await tester.tap(find.text('User Testing'));
    await tester.pumpAndSettle();
    expect(find.text('Results (0 of about 10 participants)'), findsOneWidget);
  });

  testWidgets('Each user has their own medicines', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    expect(find.text('Aspirin'), findsWidgets);

    await openTab(tester, 'More');
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Other Person');
    await tester.enterText(fields.at(1), 'other@example.com');
    await tester.enterText(fields.at(2), 'secret2');
    await tester.enterText(fields.at(3), 'secret2');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    await acceptDisclaimer(tester);
    await openTab(tester, 'Medicines');
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  // ---------------- Next step ----------------

  testWidgets('After adding a medicine, the next step leads to the Daily Diary', (tester) async {
    await startApp(tester);
    expect(find.byKey(const ValueKey('next-step')), findsNothing);
    await addMedicine(tester, 'Aspirin');
    expect(nextStep("Next: write today's note"), findsOneWidget);
    await tester.tap(find.text("Next: write today's note"));
    await tester.pumpAndSettle();
    expect(find.text('Daily Diary'), findsOneWidget);
    expect(find.text('How do you feel today?'), findsOneWidget);
  });

  // ---------------- My Medicines (Weeks 2 and 5) ----------------

  testWidgets('Add, edit and delete a medicine', (tester) async {
    await startApp(tester);
    expect(find.text('No medicines yet'), findsOneWidget);

    await addMedicine(tester, 'Aspirin');
    expect(find.text('Aspirin'), findsWidgets);

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit medicine'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '500 mg');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('500 mg'), findsWidgets);

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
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
    expect(find.text('Aspirin'), findsWidgets);
  });

  testWidgets('Week 5: unknown drug is not added', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Parol');
    expect(find.textContaining('Not found in the drug database'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget); // dialog stays open
  });

  testWidgets('Week 5: server offline -> save anyway, marked as not checked', (tester) async {
    await startApp(tester, offline: true);
    await addMedicine(tester, 'Aspirin');
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Save anyway'));
    await tester.pumpAndSettle();
    expect(find.text('Aspirin'), findsWidgets);
    expect(find.text('Not checked yet (server offline). Tap to check.'), findsOneWidget);
  });

  testWidgets('Medicine details: Common and Rare Side Effects', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await tester.tap(find.text('Aspirin').last); // the row under "All medicines"
    await tester.pumpAndSettle();

    expect(find.text('Common Side Effects (1)'), findsOneWidget);
    expect(find.text('Rare Side Effects (1)'), findsOneWidget);
    expect(find.text('Nausea (common)'), findsOneWidget);
    expect(find.text('Dizziness (infrequent)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'dizz');
    await tester.pump();
    expect(find.text('Nausea (common)'), findsNothing);
    expect(find.text('Common Side Effects (0)'), findsOneWidget);
  });

  testWidgets('Medicine details say clearly when no data is found', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(MaterialApp(
      home: MedicineDetailScreen(
        api: fakeApi(),
        medicine: Medicine(id: '1', name: 'Parol', addedAt: DateTime(2026), matchedDrug: 'parol'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('No side-effect information found'), findsOneWidget);
  });

  // ---------------- Daily Diary ----------------

  testWidgets('Diary: symptom buttons, Save and Analyze, previous symptoms', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await openTab(tester, 'Diary');
    expect(find.text('Write a note or choose at least one symptom.'), findsOneWidget);
    expect(find.text('Previous symptoms (0)'), findsOneWidget);

    await logSymptom(tester, chips: ['Headache']);
    expect(find.text('Side Effect Report'), findsOneWidget); // report opened

    await openTab(tester, 'Diary');
    expect(find.text('Previous symptoms (1)'), findsOneWidget);
    expect(find.text('3/10'), findsWidgets); // default severity
  });

  // ---------------- Side Effect Report (Week 6) ----------------

  testWidgets('Report cards: rare side effect with all details', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await logSymptom(tester, chips: ['Dizziness']);

    expect(find.text('Rare Side Effects (1)'), findsOneWidget);
    expect(find.text('A rare side effect was found. Tell your doctor or pharmacist.'),
        findsOneWidget);
    await tester.tap(find.text('Show details'));
    await tester.pumpAndSettle();
    expect(fact('Possibly related medicine', 'Aspirin'), findsOneWidget);
    expect(fact('How common', 'Rare (less than 1 in 100 people): Aspirin (infrequent)'),
        findsOneWidget);
    expect(fact('Your severity', '3 / 10'), findsOneWidget);
    expect(fact('openFDA reports', '1234 with Aspirin'), findsOneWidget);
    expect(find.textContaining('Next step: Tell your doctor or pharmacist'), findsOneWidget);
  });

  testWidgets('Serious warnings are shown first, even with a common side effect', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await logSymptom(tester, chips: ['Nausea', 'Chest pain']);

    expect(find.text('Seek Medical Attention'), findsOneWidget);
    expect(find.text('Serious Warnings (1)'), findsOneWidget);
    expect(find.text('Common Side Effects (1)'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Serious Warnings (1)')).dy,
        lessThan(tester.getTopLeft(find.text('Common Side Effects (1)')).dy));
  });

  testWidgets('Description is read by Gemini (Week 6 team flow)', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await logSymptom(tester, text: 'I feel dizzy and my skin is itchy');

    expect(find.textContaining('read by Gemini AI'), findsOneWidget);
    expect(find.text('You wrote: "itchy skin"'), findsOneWidget);
    expect(find.text('Unknown (1)'), findsOneWidget); // itching is not listed for aspirin
    expect(find.text('Rare Side Effects (1)'), findsOneWidget); // dizziness
  });

  testWidgets('Without Gemini the description uses the offline word list', (tester) async {
    await startApp(tester, gemini: false);
    await addMedicine(tester, 'Aspirin');
    await logSymptom(tester, text: 'No headache today, but I feel dizzy.');

    expect(find.textContaining('Gemini is not available'), findsOneWidget);
    expect(find.text('Dizziness'), findsWidgets);
    expect(find.text('Headache'), findsNothing); // "No headache" is skipped
  });

  testWidgets('Report guides the user when something is missing', (tester) async {
    await startApp(tester, tab: 'Report');
    expect(find.text('No notes yet'), findsOneWidget);
    await tester.tap(find.text('Write a note'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Diary'), findsWidgets);

    await logSymptom(tester, chips: ['Headache']);
    expect(find.text('Add your medicines first'), findsOneWidget);
  });

  // ---------------- My Profile ----------------

  testWidgets('My Profile: allergy matches a saved medicine, conditions are saved', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');

    await openTab(tester, 'More');
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    expect(find.text('No allergies added.'), findsOneWidget);

    await tester.tap(find.text('Add allergy'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'aspirin');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diabetes'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Check my medicines'));
    await tester.tap(find.widgetWithText(FilledButton, 'Check my medicines'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aspirin matches your allergy "aspirin"'), findsOneWidget);

    final saved = await const LocalStorage().loadProfile();
    expect(saved.allergies, ['aspirin']);
    expect(saved.conditions, {'Diabetes'});

    await tester.pageBack();
    await tester.pumpAndSettle();
    await openTab(tester, 'Medicines');
    expect(find.text('Matches your allergy "aspirin"'), findsOneWidget);
  });

  test('Doctor report lists the profile', () {
    final text = buildReportText(
      userName: 'Test',
      profile: const UserProfile(age: 45, allergies: ['Penicillin'], conditions: {'Diabetes'}),
      medicines: const [],
      entries: const [],
    );
    expect(text, contains('- Age: 45'));
    expect(text, contains('- Allergies: Penicillin'));
    expect(text, contains('- Chronic conditions: Diabetes'));
  });

  // ---------------- User Testing (Week 7) ----------------

  testWidgets('User Testing saves a real participant answer', (tester) async {
    await startApp(tester, tab: 'More');
    await tester.tap(find.text('User Testing'));
    await tester.pumpAndSettle();

    expect(find.text('Results (0 of about 10 participants)'), findsOneWidget);
    expect(find.text('Please answer all 5 questions.'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Yes').at(i));
      await tester.pump();
    }
    await tester.tap(find.byTooltip('4 of 5'));
    await tester.pump();
    await tester.tap(find.text('Submit answers'));
    await tester.pumpAndSettle();

    expect(find.text('Results (1 of about 10 participants)'), findsOneWidget);
    expect(find.text('Average rating: 4.0 / 5'), findsOneWidget);
    expect(find.text('Participant 1 · 4/5'), findsOneWidget);
  });

  // ---------------- Week 4 example (demo menu only) ----------------

  Future<void> openExample(WidgetTester tester, {bool offline = false}) async {
    tallScreen(tester);
    await const LocalStorage().saveMedicines(
        [Medicine(id: '1', name: 'Aspirin', addedAt: DateTime(2026), matchedDrug: 'aspirin')]);
    await tester.pumpWidget(
        MaterialApp(home: ReportScreen(api: fakeApi(offline: offline), exampleOnly: true)));
    await tester.pumpAndSettle();
  }

  testWidgets('Example report uses the medicines and only warns for a red flag', (tester) async {
    await openExample(tester);
    expect(find.text('Example note, your medicines'), findsOneWidget);
    expect(find.text('Medicines: aspirin'), findsOneWidget);
    expect(find.text('Seek Medical Attention'), findsNothing);
    expect(find.text('A rare side effect was found. Tell your doctor or pharmacist.'),
        findsOneWidget);

    await tester.tap(find.text('Add a red-flag example (chest pain)'));
    await tester.pumpAndSettle();
    expect(find.text('Seek Medical Attention'), findsOneWidget);

    await tester.tap(find.byTooltip('How results are sorted'));
    await tester.pumpAndSettle();
    expect(find.text('How results are sorted'), findsWidgets);
  });

  testWidgets('Example report falls back to example data without a server', (tester) async {
    await openExample(tester, offline: true);
    expect(find.text('Example data (no server)'), findsOneWidget);
    expect(find.text('Seek Medical Attention'), findsNothing);
    expect(find.text('Common Side Effect'), findsWidgets);
  });
}
