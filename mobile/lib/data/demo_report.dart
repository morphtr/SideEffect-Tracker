import '../models/report.dart';

/// WEEK 4 — Dummy data for the report screen (no backend yet).
/// Frequencies are written in the same form SIDER uses.
///
/// Fix after the mid-point demo: the example note used to contain
/// "chest pain", so the report ALWAYS said "See a doctor", whatever
/// medicine the user added. Now the normal example has no red flag;
/// the chest-pain example is only shown when the user turns it on.
const demoNote =
    'I feel dizzy, my stomach hurts and I have a headache. '
    'My knee hurts too.';

/// Optional red-flag sentence, to show alert rule 1 on purpose.
const redFlagNote = 'Last night I had some chest pain.';

/// The symptoms of the example note: (user's words, standard SIDER term).
/// Until Week 6 these are fixed; then they come from the diary note
/// through the backend (Gemini + SIDER matching).
const exampleSymptoms = [
  ('dizzy', 'Dizziness'),
  ('my stomach hurts', 'Abdominal pain'),
  ('headache', 'Headache'),
  ('my knee hurts', 'Arthralgia'),
];
const redFlagSymptom = ('chest pain', 'Chest pain');

const demoMedicines = ['aspirin', 'ibuprofen'];

const demoReport = Report(symptoms: [
  SymptomResult(
    text: 'dizzy',
    term: 'Dizziness',
    matches: [
      DrugMatch(
          drug: 'aspirin',
          known: true,
          frequency: 'infrequent',
          freqLower: 0.001,
          freqUpper: 0.01),
      DrugMatch(
          drug: 'ibuprofen',
          known: true,
          frequency: '3%',
          freqLower: 0.03,
          freqUpper: 0.03),
    ],
  ),
  SymptomResult(
    text: 'my stomach hurts',
    term: 'Abdominal pain',
    matches: [
      DrugMatch(
          drug: 'aspirin',
          known: true,
          frequency: 'common',
          freqLower: 0.01,
          freqUpper: 1.0),
      DrugMatch(
          drug: 'ibuprofen',
          known: true,
          frequency: 'common',
          freqLower: 0.01,
          freqUpper: 1.0),
    ],
  ),
  SymptomResult(
    text: 'headache',
    term: 'Headache',
    matches: [
      DrugMatch(drug: 'aspirin', known: false),
      DrugMatch(drug: 'ibuprofen', known: true, frequency: 'unknown'),
    ],
  ),
  SymptomResult(
    text: 'my knee hurts',
    term: 'Arthralgia',
    matches: [
      DrugMatch(drug: 'aspirin', known: false),
      DrugMatch(drug: 'ibuprofen', known: false),
    ],
  ),
]);

/// Dummy result for the red-flag example (used when the server is off).
const demoRedFlag = SymptomResult(
    text: 'chest pain',
    term: 'Chest pain',
    matches: [
      DrugMatch(drug: 'aspirin', known: false),
      DrugMatch(
          drug: 'ibuprofen',
          known: true,
          frequency: 'rare',
          freqLower: 0,
          freqUpper: 0.001),
    ],
  );
