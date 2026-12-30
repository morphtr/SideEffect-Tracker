import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sideeffect_tracker/main.dart';
import 'package:sideeffect_tracker/data/symptom_presets.dart';
import 'package:sideeffect_tracker/data/turkish_names.dart';
import 'package:sideeffect_tracker/logic/health_report.dart';
import 'package:sideeffect_tracker/logic/note_analyzer.dart';
import 'package:sideeffect_tracker/logic/symptom_history.dart';
import 'package:sideeffect_tracker/logic/usability_stats.dart';
import 'package:sideeffect_tracker/models/diary_entry.dart';
import 'package:sideeffect_tracker/models/medicine.dart';
import 'package:sideeffect_tracker/models/user_profile.dart';
import 'package:sideeffect_tracker/screens/equivalents_screen.dart';
import 'package:sideeffect_tracker/screens/medicine_detail_screen.dart';
import 'package:sideeffect_tracker/screens/pre_check_screen.dart';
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

/// Medicines tab: opens "Ask before you take" and checks [name].
Future<void> askBeforeTaking(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const ValueKey('pre-check')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), name);
  await tester.tap(find.text('Check'));
  await tester.pumpAndSettle();
}

/// Diary: chooses symptom buttons, writes an optional description and
/// presses "Save and Analyze" (which opens the report).
Future<void> logSymptom(WidgetTester tester,
    {List<String> chips = const [], String text = ''}) async {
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
Finder fact(String label, String value) => find
    .ancestor(
      of: find.textContaining(value),
      matching: find.ancestor(of: find.text(label), matching: find.byType(Column)),
    )
    .first;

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
    expect(find.text('0 participants  |  Round 1: 0  |  Round 2: 0'), findsOneWidget);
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
    // A similar name can be another medicine: ask first.
    expect(find.textContaining('Did you mean Aspirin?'), findsOneWidget);
    expect(await const LocalStorage().loadMedicines(), isEmpty);
    await tester.tap(find.text('Yes, add'));
    await tester.pumpAndSettle();
    expect((await const LocalStorage().loadMedicines()).single.name, 'Aspirin');
    expect(find.text('In Turkish: asetilsalisilik asit'), findsOneWidget);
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

  testWidgets('Medicine screen: what to watch for, and Log a symptom opens the diary',
      (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    await tester.tap(find.text('Aspirin').last);
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('watch-card'));
    expect(find.descendant(of: card, matching: find.text('What to watch for')), findsOneWidget);
    // Common first, then rare, then "listed" (frequency unknown).
    final labels = [
      for (final t
          in tester.widgetList<Text>(find.descendant(of: card, matching: find.byType(Text))))
        t.textSpan?.toPlainText() ?? t.data ?? '',
    ].where((s) => s.contains('  ')).toList();
    expect(labels, ['Nausea  common', 'Dizziness  rare', 'Headache  listed']);
    expect(find.textContaining('Do not stop or change the dose'), findsOneWidget);
    expect(find.textContaining('Get help right away (112)'), findsOneWidget);

    await tester.ensureVisible(find.text('Log a symptom'));
    await tester.tap(find.text('Log a symptom'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Diary'), findsOneWidget);
    // The entry is already linked to the medicine.
    expect(find.text('Aspirin'), findsWidgets);
    expect(find.text('Related medicine'), findsOneWidget);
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
    expect(
        find.text('A rare side effect was found. Tell your doctor or pharmacist.'), findsOneWidget);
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
    // Pinned strip and banner both offer a one-tap 112 call.
    expect(find.byKey(const ValueKey('pinned-warning')), findsOneWidget);
    expect(find.text('Call 112'), findsNWidgets(2));
    // Combined check: the card lists each medicine.
    expect(find.text('Aspirin'), findsWidgets);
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

  // ---------------- Taken, chips, history ----------------

  testWidgets('My Medicines: one tap marks a medicine as taken today', (tester) async {
    await startApp(tester);
    await addMedicine(tester, 'Aspirin');
    expect(find.text('Today: 0 of 1 taken'), findsOneWidget);
    await tester.tap(find.byTooltip('Mark as taken'));
    await tester.pumpAndSettle();
    expect(find.text('Today: 1 of 1 taken'), findsOneWidget);
    expect(find.text('All medicines taken today.'), findsOneWidget);
    expect(await const LocalStorage().loadTaken(DateTime.now()), hasLength(1));
    await tester.tap(find.byTooltip('Taken today (tap to undo)'));
    await tester.pumpAndSettle();
    expect(find.text('Today: 0 of 1 taken'), findsOneWidget);
  });

  testWidgets('Diary: a symptom button writes its sentence into the note', (tester) async {
    await startApp(tester, tab: 'Diary');
    final note = find.byType(TextField).first;
    await tester.tap(find.text('Dizziness'));
    await tester.pump();
    await tester.tap(find.text('Stomach pain'));
    await tester.pump();
    expect(tester.widget<TextField>(note).controller!.text, 'I feel dizzy. My stomach hurts.');
    await tester.tap(find.text('Dizziness'));
    await tester.pump();
    expect(tester.widget<TextField>(note).controller!.text, 'My stomach hurts.');
    expect(find.byTooltip('Speak your note'), findsOneWidget);
  });

  test('Every button sentence is read as the same symptom by the word list', () {
    for (final entry in presetPhrases.entries) {
      final found = findSymptomsOffline(entry.value).map((f) => f.term).toList();
      expect(found, contains(entry.key), reason: entry.value);
    }
  });

  test('History: count and days after starting the medicine', () {
    DiaryEntry e(String id, DateTime at, List<String> s) => DiaryEntry(
        id: id,
        text: '',
        date: at,
        createdAt: at,
        startedAt: at,
        symptoms: s,
        intensity: 5,
        medicine: 'Ibuprofen');
    final entries = [
      e('1', DateTime(2026, 12, 20, 10), ['Dizziness']),
      e('2', DateTime(2026, 12, 22, 9), ['Dizziness', 'Headache']),
    ];
    final meds = [
      Medicine(
          id: 'm',
          name: 'Ibuprofen',
          addedAt: DateTime(2026, 12, 17),
          startDate: DateTime(2026, 12, 17)),
    ];
    final h = symptomHistory(
        current: entries.last, terms: ['Dizziness'], entries: entries, medicines: meds);
    expect(h.single.count, 2);
    expect(h.single.daysAfterStart, 3);
    expect(h.single.sentence, contains('First time 3 days after starting Ibuprofen.'));
    final days =
        severityByDay(terms: ['Dizziness'], entries: entries, today: DateTime(2026, 12, 22));
    expect(days, hasLength(14));
    expect(days.last.$2, 5);
    expect(days[days.length - 3].$2, 5); // 20 Dec
    expect(days[days.length - 2].$2, 0); // 21 Dec: nothing
  });

  test('History sentence: two reports today say "today", not "since today"', () {
    final now = DateTime.now();
    final h = SymptomHistory(term: 'Dizziness', count: 2, first: now);
    expect(h.sentence, 'Reported 2 times today.');
    expect(
        SymptomHistory(term: 'Dizziness', count: 1, first: now).sentence, 'Reported once, today.');
  });

  // ---------------- Small phones ----------------

  for (final width in [320.0, 360.0]) {
    testWidgets('No text overflows on a ${width.round()} px phone with large text', (tester) async {
      await startApp(tester);
      // Narrow phone, very tall so every card is built; phone font at 130 %.
      tester.view.physicalSize = Size(width * 2, 6000);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      await addMedicine(tester, 'Aspirin');
      await tester.tap(find.byTooltip('Mark as taken'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aspirin').last);
      await tester.pumpAndSettle(); // medicine screen + What to watch for
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Serious + common + rare cards, pinned warning, history.
      await logSymptom(tester, chips: ['Nausea', 'Dizziness', 'Chest pain']);
      expect(find.text('Seek Medical Attention'), findsOneWidget);
      await tester.tap(find.text('Show details').first);
      await tester.pumpAndSettle();

      await openTab(tester, 'More');
      await tester.tap(find.text('My Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Check my medicines'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('User Testing'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openTab(tester, 'Medicines');
      await const LocalStorage().saveProfile(const UserProfile(
          allergies: ['Penicillin'], conditions: {'Asthma / COPD', 'High blood pressure'}));
      await askBeforeTaking(tester, 'Nurofen');
      expect(find.text('Important warning'), findsOneWidget);
      await tester.tap(find.text('Other brands'));
      await tester.pumpAndSettle();
      expect(find.text('Advil'), findsOneWidget);
      // Any RenderFlex overflow above would have failed the test.
      expect(tester.takeException(), isNull);
    });
  }

  // ---------------- Ask before you take, other brands ----------------

  Medicine med(String name, {String? matched}) =>
      Medicine(id: name, name: name, addedAt: DateTime(2026), matchedDrug: matched);

  testWidgets('Ask before you take: sends the profile and shows each reason once', (tester) async {
    tallScreen(tester);
    Map<String, dynamic>? sent;
    await const LocalStorage().saveMedicines([med('Coumadin')]);
    await const LocalStorage().saveProfile(const UserProfile(
        allergies: ['Penicillin'], conditions: {'Asthma / COPD', 'Thyroid disorder'}));
    await tester
        .pumpWidget(MaterialApp(home: PreCheckScreen(api: fakeApi(onPreCheck: (b) => sent = b))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Nurofen');
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(sent, {
      'candidate_drug': 'Nurofen',
      'current_medicines': ['Coumadin'],
      'allergies': ['Penicillin'],
      'chronic_conditions': ['asthma', 'COPD', 'thyroid'],
    });
    expect(find.byKey(const ValueKey('risk-high')), findsOneWidget);
    expect(find.text('With your medicine: Coumadin'), findsOneWidget);
    expect(find.text('Your illness: Asthma / COPD'), findsOneWidget);
    expect(find.text('Your illness: Thyroid disorder'), findsOneWidget);
    // Two ingredients: the more serious one is shown.
    expect(find.textContaining('codeine mentions this in its strongest'), findsNWidgets(2));

    // Another name: the old answer must not stay on the screen.
    await tester.enterText(find.byType(TextField), 'Par');
    await tester.pump();
    expect(find.byKey(const ValueKey('risk-high')), findsNothing);
  });

  testWidgets('Ask before you take: no conflict is not called safe', (tester) async {
    await startApp(tester);
    await askBeforeTaking(tester, 'Parol');
    expect(find.text('No conflict found'), findsOneWidget);
    expect(find.textContaining('This does not prove that it is safe'), findsOneWidget);
    expect(find.textContaining('or they cannot be checked'), findsOneWidget); // empty profile
  });

  testWidgets('Ask before you take: no label, unknown medicine, own medicine', (tester) async {
    tallScreen(tester);
    Map<String, dynamic>? sent;
    await const LocalStorage().saveMedicines([med('Aspirin')]);
    await tester
        .pumpWidget(MaterialApp(home: PreCheckScreen(api: fakeApi(onPreCheck: (b) => sent = b))));
    await tester.pumpAndSettle();
    Future<void> check(String name) async {
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
    }

    await check('Ventolin');
    expect(find.text('Could not be checked'), findsOneWidget);
    await check('qqqq');
    expect(find.textContaining('Not found.'), findsOneWidget);
    await check('aspirin');
    expect(sent!['current_medicines'], isEmpty); // not a duplicate of itself
    expect(find.textContaining('Do not stop it on your own'), findsOneWidget);
  });

  testWidgets('Ask before you take: server offline is not an answer', (tester) async {
    await startApp(tester, offline: true);
    await askBeforeTaking(tester, 'Parol');
    expect(find.textContaining('Nothing was checked.'), findsOneWidget);
    expect(find.text('No conflict found'), findsNothing);
  });

  testWidgets('My Profile has a button to Ask before you take', (tester) async {
    await startApp(tester, tab: 'More');
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kidney disease'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Ask before you take'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Nurofen');
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.text('Your illness: Kidney disease'), findsOneWidget);

    // The profile opened from here has no second button (no endless loop).
    await tester.tap(find.text('Edit My Profile'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Ask before you take'), findsNothing);
  });

  testWidgets('Other brands: same ingredient and combinations are separate', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(MaterialApp(home: EquivalentsScreen(name: 'Nurofen', api: fakeApi())));
    await tester.pumpAndSettle();
    final other = tester.getTopLeft(find.text('Not the same medicine')).dy;
    expect(tester.getTopLeft(find.text('Advil')).dy, lessThan(other));
    expect(tester.getTopLeft(find.text('Ibucold C')).dy, greaterThan(other));
  });

  test('Turkish names and brands become database names', () {
    expect(databaseName('PARASETAMOL'), 'acetaminophen');
    expect(databaseName('varfarİn'), 'warfarin');
    expect(databaseName('Claritin'), 'loratadine'); // not carnitine
    expect(databaseName('Nurofen'), 'Nurofen'); // the backend knows it
    expect(turkishName('Aspirin'), 'asetilsalisilik asit');
    expect(turkishNameBeside('Ibuprofen', 'ibuprofen'), isNull);
    expect(isMissingFromDatabase('Novalgin'), isTrue); // not methimazole
  });

  test('Answers keep the names the user wrote', () async {
    Map<String, dynamic>? sent;
    final r = await fakeApi(onPreCheck: (b) => sent = b).preCheckDrug('Nurofen',
        medicines: ['Xarelto'], allergies: ['Parasetamol'], conditions: []);
    expect(sent!['current_medicines'], ['rivaroxaban']);
    expect(sent!['allergies'], ['acetaminophen']);
    expect(r!.warnings.single.subject, 'Xarelto');
  });

  testWidgets('Ask before you take: a similar name is shown before the answer', (tester) async {
    await startApp(tester);
    await askBeforeTaking(tester, 'parrol');
    expect(find.textContaining('You typed "parrol"'), findsOneWidget);
    expect(find.textContaining('do not use this answer'), findsOneWidget);
  });

  test('An ingredient allergy matches a brand name', () {
    const p = UserProfile(allergies: ['Ibuprofen']);
    expect(p.allergyForMedicine(med('Nurofen', matched: 'ibuprofen')), 'Ibuprofen');
    expect(p.allergyForMedicine(med('Parol', matched: 'acetaminophen')), isNull);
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

  testWidgets('User Testing: timed tasks are saved and compared by round', (tester) async {
    await startApp(tester, tab: 'More');
    await tester.tap(find.text('User Testing'));
    await tester.pumpAndSettle();
    expect(find.text('No sessions yet. Results appear here after the first participant.'),
        findsOneWidget);

    for (var i = 0; i < 3; i++) {
      final card = find.byKey(ValueKey('task-$i'));
      await tester.ensureVisible(card);
      await tester.tap(find.descendant(of: card, matching: find.text('Start')));
      await tester.pump(Duration(seconds: 10 + i * 5)); // the participant does the task
      await tester.tap(find.descendant(of: card, matching: find.text('Stop')));
      await tester.pump();
      await tester.tap(find.descendant(of: card, matching: find.text('Done alone')));
      await tester.tap(find.byKey(ValueKey('task-$i-difficulty-2')));
      await tester.pump();
    }
    await tester.ensureVisible(find.byKey(const ValueKey('overall-4')));
    await tester.tap(find.byKey(const ValueKey('overall-4')));
    await tester.pump();
    await tester.ensureVisible(find.text('Save session'));
    await tester.tap(find.text('Save session'));
    await tester.pumpAndSettle();

    expect(find.text('1 participants  |  Round 1: 1  |  Round 2: 0'), findsOneWidget);
    final saved = await const LocalStorage().loadUsabilitySessions();
    expect(saved.single['round'], 1);
    expect([for (final t in saved.single['tasks'] as List) t['seconds']], [10, 15, 20]);
  });

  test('Usability stats: round 2 faster than round 1', () {
    Map<String, dynamic> session(int round, int seconds, String result) => {
          'id': '$round$seconds',
          'date': '2026-12-22T10:00:00',
          'participant': 'P',
          'round': round,
          'tasks': [
            for (var i = 0; i < 3; i++)
              {'seconds': seconds, 'result': result, 'difficulty': 3, 'stuck': ''},
          ],
          'overall': 4,
          'comment': '',
        };
    final sessions = [
      session(1, 40, 'done'),
      session(1, 60, 'help'),
      session(2, 25, 'done'),
      session(2, 25, 'done'),
    ];
    expect(taskStats(sessions, 1, 2)!.avgSeconds, 50);
    expect(taskStats(sessions, 1, 2)!.successRate, 0.5);
    expect(speedUp(sessions, 2), 50);
    expect(usabilityCsv(sessions).split('\n').first,
        startsWith('date,participant,round,task1_seconds'));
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
    expect(
        find.text('A rare side effect was found. Tell your doctor or pharmacist.'), findsOneWidget);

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
