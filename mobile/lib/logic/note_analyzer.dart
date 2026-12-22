import '../data/symptom_presets.dart';
import '../models/diary_entry.dart';
import '../models/report.dart';
import '../services/api_client.dart';

/// WEEK 6 — Turns a diary note into a side-effect report.
///
/// The whole team's work in one flow:
///   diary note (Student 3, this app)
///     -> POST /analyze-note (Student 1's backend)
///        -> Gemini symptom extraction + RapidFuzz SIDER matching (Student 2)
///        -> SIDER 4.1 frequencies + openFDA counts (Student 1)
///     -> alert rules + report screen (Student 3)
///
/// If Gemini is not available (no API key or no internet), the app finds
/// the symptoms itself with a small phrase list ([findSymptomsOffline]) and
/// asks POST /check-side-effects, which needs no Gemini. The report then
/// says so clearly.

/// Where the symptoms of the description came from.
/// [selected] = there was no description, only the symptom buttons.
enum AnalysisSource { gemini, offline, selected }

/// One symptom found in the note: the user's words + the SIDER term.
class FoundSymptom {
  final String text;
  final String? term; // null = no SIDER term for it
  final String method; // exact / alias / fuzzy / unmatched / phrase list

  const FoundSymptom(this.text, this.term, this.method);
}

/// The result of analysing one note.
class NoteAnalysis {
  final AnalysisSource source;
  final List<FoundSymptom> found;
  final Report report;
  final List<String> medicinesNotFound; // not in the SIDER database

  const NoteAnalysis({
    required this.source,
    required this.found,
    required this.report,
    this.medicinesNotFound = const [],
  });
}

/// Results stay while the app is open, so Gemini is not asked again for the
/// same entry. Key: entry id + medicines.
final _cache = <String, NoteAnalysis>{};

String _key(String entryId, List<String> medicines) => '$entryId|${medicines.join(',')}';

/// The analysis of a diary entry, from the cache or from the backend.
///
/// * The symptom buttons are SIDER terms already: they go straight to
///   POST /check-side-effects.
/// * The description (if any) goes to POST /analyze-note, where Gemini finds
///   the symptoms (offline word list if Gemini is not available).
/// Both results are joined into one report.
Future<NoteAnalysis> analyzeEntry(ApiClient api, DiaryEntry entry, List<String> medicines,
    {bool force = false}) async {
  final key = _key(entry.id, medicines);
  if (!force && _cache.containsKey(key)) return _cache[key]!;

  // The sentences written by the symptom buttons ("I feel dizzy.") are
  // already in entry.symptoms: only the user's own words go to Gemini, so
  // a symptom never shows up twice.
  var ownText = entry.text;
  for (final t in entry.symptoms) {
    final phrase = presetPhrases[t];
    if (phrase != null) ownText = ownText.replaceFirst(phrase, ' ');
  }
  ownText = ownText.replaceAll(RegExp(r'\s+'), ' ').trim();

  NoteAnalysis? fromText;
  if (ownText.isNotEmpty) {
    fromText = await analyzeNote(api, medicines, ownText);
  }
  final already = {
    for (final s in fromText?.report.symptoms ?? <SymptomResult>[])
      (s.term ?? s.text).toLowerCase(),
  };
  final buttons = [
    for (final t in entry.symptoms)
      if (!already.contains(t.toLowerCase())) t,
  ];
  NoteAnalysis? fromButtons;
  if (buttons.isNotEmpty) {
    final json = await api.checkSideEffects(medicines, buttons);
    fromButtons = _build(
        AnalysisSource.selected, [for (final t in buttons) FoundSymptom(t, t, 'selected')], json);
  }

  final result = NoteAnalysis(
    source: fromText?.source ?? AnalysisSource.selected,
    found: [...?fromButtons?.found, ...?fromText?.found],
    report: Report(symptoms: [
      ...?fromButtons?.report.symptoms,
      ...?fromText?.report.symptoms,
    ]),
    medicinesNotFound: {
      ...?fromButtons?.medicinesNotFound,
      ...?fromText?.medicinesNotFound,
    }.toList(),
  );
  _cache[key] = result;
  return result;
}

/// The newest cached analysis of an entry (any medicines), or null.
NoteAnalysis? cachedAnalysis(String entryId) {
  NoteAnalysis? found;
  _cache.forEach((k, v) {
    if (k.startsWith('$entryId|')) found = v;
  });
  return found;
}

Future<NoteAnalysis> analyzeNote(ApiClient api, List<String> medicines, String note) async {
  try {
    final json = await api.analyzeNote(medicines, note);
    final found = [
      for (final m in (json['symptom_mappings'] as List<dynamic>? ?? []))
        FoundSymptom(
          (m as Map<String, dynamic>)['symptom'] as String? ?? '',
          m['term'] as String?,
          m['method'] as String? ?? '',
        ),
    ];
    return _build(AnalysisSource.gemini, found, json);
  } on GeminiUnavailableException {
    final found = findSymptomsOffline(note);
    final terms = found.map((f) => f.term!).toSet().toList();
    if (terms.isEmpty) {
      return const NoteAnalysis(
          source: AnalysisSource.offline, found: [], report: Report(symptoms: []));
    }
    final json = await api.checkSideEffects(medicines, terms);
    return _build(AnalysisSource.offline, found, json);
  }
}

/// Backend answer -> the report model the alert rules use:
/// one [SymptomResult] per symptom, one [DrugMatch] per medicine.
NoteAnalysis _build(AnalysisSource source, List<FoundSymptom> found, Map<String, dynamic> json) {
  final checked = (json['medicines_checked'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  final drugs = [
    for (final m in checked)
      if (m['found'] == true) m['matched_drug'] as String,
  ];
  final notFound = [
    for (final m in checked)
      if (m['found'] != true) m['query'] as String,
  ];
  final matches = (json['matches'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

  final symptoms = <SymptomResult>[];
  final seen = <String>{};
  for (final f in found) {
    final key = (f.term ?? f.text).toLowerCase();
    if (!seen.add(key)) continue; // same term twice in the note
    symptoms.add(SymptomResult(
      text: f.text,
      term: f.term,
      matches: [
        for (final drug in drugs) _matchFor(drug, f.term, matches),
      ],
    ));
  }
  return NoteAnalysis(
    source: source,
    found: found,
    report: Report(symptoms: symptoms),
    medicinesNotFound: notFound,
  );
}

DrugMatch _matchFor(String drug, String? term, List<Map<String, dynamic>> matches) {
  if (term != null) {
    for (final m in matches) {
      if (m['medicine'] == drug &&
          (m['input_symptom'] as String?)?.toLowerCase() == term.toLowerCase()) {
        return DrugMatch(
          drug: drug,
          known: true,
          frequency: m['frequency'] as String?,
          freqLower: (m['freq_lower'] as num?)?.toDouble(),
          freqUpper: (m['freq_upper'] as num?)?.toDouble(),
          openfdaReports: m['openfda_reports'] as int?,
        );
      }
    }
  }
  return DrugMatch(drug: drug, known: false);
}

// ---------------------------------------------------------------------------
// Offline fallback: everyday words -> SIDER (MedDRA) terms.
// Every term on the right was checked against the SIDER database.

const _phrases = <String, String>{
  'dizzy': 'Dizziness',
  'dizziness': 'Dizziness',
  'lightheaded': 'Dizziness',
  'headache': 'Headache',
  'head hurts': 'Headache',
  'migraine': 'Headache',
  'nausea': 'Nausea',
  'nauseous': 'Nausea',
  'nausous': 'Nausea',
  'sick to my stomach': 'Nausea',
  'vomit': 'Vomiting',
  'threw up': 'Vomiting',
  'stomach hurts': 'Abdominal pain',
  'stomach ache': 'Abdominal pain',
  'stomachache': 'Abdominal pain',
  'stomach pain': 'Abdominal pain',
  'belly pain': 'Abdominal pain',
  'diarrhoea': 'Diarrhoea',
  'diarrhea': 'Diarrhoea',
  'constipat': 'Constipation',
  'tired': 'Fatigue',
  'fatigue': 'Fatigue',
  'exhausted': 'Fatigue',
  'weak': 'Asthenia',
  'dry mouth': 'Dry mouth',
  'mouth was dry': 'Dry mouth',
  'mouth is dry': 'Dry mouth',
  'rash': 'Rash',
  'itch': 'Pruritus',
  'hives': 'Urticaria',
  "can't sleep": 'Insomnia',
  'cannot sleep': 'Insomnia',
  'could not sleep': 'Insomnia',
  "couldn't sleep": 'Insomnia',
  'insomnia': 'Insomnia',
  'sleepy': 'Somnolence',
  'drowsy': 'Somnolence',
  'chest pain': 'Chest pain',
  'chest hurts': 'Chest pain',
  'short of breath': 'Dyspnoea',
  'shortness of breath': 'Dyspnoea',
  'difficulty breathing': 'Dyspnoea',
  "can't breathe": 'Dyspnoea',
  'cannot breathe': 'Dyspnoea',
  'breathless': 'Dyspnoea',
  'palpitation': 'Palpitations',
  'heart is racing': 'Palpitations',
  'heart was racing': 'Palpitations',
  'racing heart': 'Palpitations',
  'knee hurts': 'Arthralgia',
  'joint pain': 'Arthralgia',
  'joints hurt': 'Arthralgia',
  'muscle pain': 'Myalgia',
  'muscles hurt': 'Myalgia',
  'muscle cramp': 'Muscle spasms',
  'back pain': 'Back pain',
  'back hurts': 'Back pain',
  'cough': 'Cough',
  'high fever': 'Hyperpyrexia',
  'fever': 'Body temperature increased',
  'anxious': 'Anxiety',
  'anxiety': 'Anxiety',
  'depressed': 'Depression',
  'blurred vision': 'Vision blurred',
  'blurry vision': 'Vision blurred',
  'shaking': 'Tremor',
  'tremor': 'Tremor',
  'indigestion': 'Dyspepsia',
  'heartburn': 'Dyspepsia',
  'no appetite': 'Decreased appetite',
  'not hungry': 'Decreased appetite',
  'swollen ankles': 'Oedema peripheral',
  'swollen legs': 'Oedema peripheral',
  'ringing in my ears': 'Tinnitus',
  'tinnitus': 'Tinnitus',
  'sweating': 'Hyperhidrosis',
  'sweaty': 'Hyperhidrosis',
  'face swelling': 'Angioedema',
  'swollen face': 'Angioedema',
  'swollen lips': 'Angioedema',
  'swollen tongue': 'Angioedema',
  'throat tightness': 'Throat tightness',
  'hair loss': 'Alopecia',
  'losing hair': 'Alopecia',
  'tingling': 'Paraesthesia',
  'numb': 'Hypoaesthesia',
  'stuffy nose': 'Nasal congestion',
  'blocked nose': 'Nasal congestion',
  'runny nose': 'Rhinorrhoea',
  'sore throat': 'Oropharyngeal pain',
  'bloated': 'Abdominal distension',
  'gas': 'Flatulence',
  'confused': 'Confusional state',
  'fainted': 'Syncope',
  'passed out': 'Syncope',
  'nosebleed': 'Epistaxis',
  'nose bleed': 'Epistaxis',
  'bruise': 'Increased tendency to bruise',
  'chills': 'Chills',
  'flushing': 'Flushing',
  'spinning': 'Vertigo',
  'vertigo': 'Vertigo',
  'heart beats fast': 'Tachycardia',
};

/// Words that cancel a symptom when they come just before it:
/// "no headache", "not dizzy", "without nausea".
const _negations = ['no ', 'not ', 'without ', "don't have ", 'never '];

/// Finds symptoms in a note without Gemini. Very simple on purpose:
/// it is only the fallback, Gemini (Student 2) is the real extractor.
List<FoundSymptom> findSymptomsOffline(String note) {
  final text = ' ${note.toLowerCase().replaceAll('’', "'")} ';
  final result = <FoundSymptom>[];
  final terms = <String>{};
  // Longer phrases first, so "chest pain" wins over shorter words.
  final keys = _phrases.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final phrase in keys) {
    var at = text.indexOf(phrase);
    while (at != -1) {
      // Only whole words at the start ("itch" also finds "itchy").
      final startsWord = !RegExp(r'[a-z]').hasMatch(text[at - 1]);
      final before = text.substring((at - 14).clamp(0, at), at);
      // The negation must be in the same sentence part.
      final clause = before.split(RegExp(r'[.,;!?]|\bbut\b')).last;
      final negated = _negations.any(clause.contains);
      if (startsWord && !negated) {
        final term = _phrases[phrase]!;
        if (terms.add(term)) result.add(FoundSymptom(phrase, term, 'phrase list'));
        break;
      }
      at = text.indexOf(phrase, at + 1);
    }
  }
  return result;
}
