import '../models/report.dart';

/// Alert rules: how each symptom of a diary entry is shown on the report.
/// (The same rules are written as a table in docs/alert_rules.md.)
///
/// HOW OFTEN (frequency, from the SIDER 4.1 database) and HOW SERIOUS
/// (seriousness, from fixed safety rules) are judged SEPARATELY:
///
///   * Serious Warning - the symptom is on the safety list below (chest
///     pain, difficulty breathing, severe allergic reaction, fainting,
///     seizure, high fever, serious bleeding). This wins over everything else, because a
///     common side effect can still be serious. The card still shows how
///     often it happens.
///   * Rare Side Effect   - a known side effect, less than 1 in 100 people
///     (if two medicines disagree, rare wins: it is the one to tell a doctor).
///   * Common Side Effect - a known side effect, 1 or more in 100 people.
///   * Unknown            - not enough information: not listed for the
///     user's medicines, or listed without a frequency.
///
/// The app never gives a diagnosis and never tells the user to stop or
/// change a medicine.
enum AlertLevel {
  // Order = priority (most important first).
  serious,
  rare,
  common,
  unknown,
}

/// The order of the sections on the report screen.
const reportOrder = [AlertLevel.serious, AlertLevel.common, AlertLevel.rare, AlertLevel.unknown];

/// How often a side effect happens, from SIDER's frequency data.
enum FrequencyClass { common, rare, unknown }

/// What to show for one symptom.
class Alert {
  final AlertLevel level;
  final String? redFlag; // "Chest pain", ... (serious only)
  final String medicines; // possibly related medicines, or a "none" text
  final String frequency; // how often, in plain words
  final String nextStep; // what the user should do

  const Alert({
    required this.level,
    this.redFlag,
    required this.medicines,
    required this.frequency,
    required this.nextStep,
  });

  String get title => levelTitle(level);
}

String levelTitle(AlertLevel level) => switch (level) {
      AlertLevel.serious => 'Serious Warning',
      AlertLevel.common => 'Common Side Effect',
      AlertLevel.rare => 'Rare Side Effect',
      AlertLevel.unknown => 'Unknown',
    };

/// Safety list: words that mark a serious symptom. We look for them in both
/// the standard term ("Dyspnoea") and the user's own words ("can't breathe").
const redFlagKeywords = <String, List<String>>{
  'Chest pain': ['chest pain', 'chest discomfort', 'chest tightness', 'angina'],
  'Difficulty breathing': [
    'difficulty breathing',
    'shortness of breath',
    'short of breath',
    'cannot breathe',
    "can't breathe",
    'breathless',
    'dyspnoea',
    'dyspnea',
    'respiratory distress',
    'bronchospasm',
  ],
  'Severe allergic reaction': [
    'severe allergic',
    'anaphyla', // anaphylaxis, anaphylactic reaction, anaphylactic shock
    'angioedema',
    'face swelling',
    'swelling of the face',
    'swollen face',
    'face oedema',
    'swollen tongue',
    'tongue swelling',
    'lip swelling',
    'swollen lips',
    'throat swelling',
    'throat tightness',
  ],
  'Fainting': ['syncope', 'fainted', 'fainting', 'passed out', 'loss of consciousness'],
  'Seizure': ['seizure', 'convulsion'],
  'High fever': ['high fever', 'hyperpyrexia', 'very high temperature'],
  'Serious bleeding': [
    'vomiting blood',
    'haematemesis',
    'hematemesis',
    'blood in stool',
    'black stool',
    'melaena',
    'melena',
    'gastrointestinal haemorrhage',
  ],
};

/// Returns the safety-list group ("Chest pain", ...) or null if none.
String? redFlagOf(SymptomResult symptom) {
  final words = '${symptom.term ?? ''} ${symptom.text}'.toLowerCase();
  for (final entry in redFlagKeywords.entries) {
    if (entry.value.any(words.contains)) return entry.key;
  }
  return null;
}

/// SIDER gives frequencies as fractions (0.01 = 1 %). We follow the usual
/// medical scale: "common" means at least 1 in 100 patients.
const commonThreshold = 0.01;

FrequencyClass classifyFrequency(DrugMatch match) {
  // 1) Numbers are the most exact information, use them first.
  //    "common" in SIDER = 0.01 to 1.0, so we look at the lower bound.
  final number = match.freqLower ?? match.freqUpper;
  if (number != null) {
    return number >= commonThreshold ? FrequencyClass.common : FrequencyClass.rare;
  }
  // 2) No numbers: use the word.
  final word = (match.frequency ?? '').toLowerCase().trim();
  if (['very common', 'common', 'frequent'].contains(word)) {
    return FrequencyClass.common;
  }
  if (['uncommon', 'infrequent', 'rare', 'very rare', 'postmarketing'].contains(word)) {
    return FrequencyClass.rare;
  }
  return FrequencyClass.unknown;
}

String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Aspirin (2%)" / "Aspirin (common)" / "Aspirin"
String _drugLabel(DrugMatch m) {
  final f = m.frequency;
  return (f == null || f.isEmpty || f == 'unknown')
      ? capitalize(m.drug)
      : '${capitalize(m.drug)} ($f)';
}

String _frequencyText(List<DrugMatch> known) {
  if (known.isEmpty) return 'Not listed as a side effect of your medicines.';
  final parts = <String>[];
  for (final c in FrequencyClass.values) {
    final drugs = known.where((m) => classifyFrequency(m) == c).map(_drugLabel).toList();
    if (drugs.isEmpty) continue;
    parts.add(switch (c) {
      FrequencyClass.common => 'Common (1 or more in 100 people): ${drugs.join(', ')}',
      FrequencyClass.rare => 'Rare (less than 1 in 100 people): ${drugs.join(', ')}',
      FrequencyClass.unknown => 'Listed, but how often is not known: ${drugs.join(', ')}',
    });
  }
  return '${parts.join('. ')}.';
}

/// Applies the rules to one symptom. [intensity] is what the user reported
/// (1-10); it changes the advice, not the category.
Alert alertFor(SymptomResult symptom, {int? intensity}) {
  final known = symptom.knownMatches;
  final medicines = known.isEmpty
      ? 'None of your medicines lists this symptom'
      : known.map((m) => capitalize(m.drug)).join(', ');
  final frequency = _frequencyText(known);
  final strong = intensity != null && intensity >= 8
      ? ' You rated it $intensity/10, so contact your doctor or pharmacist soon.'
      : '';

  // Serious first: a symptom on the safety list needs medical attention
  // even when it is a common side effect.
  final redFlag = redFlagOf(symptom);
  if (redFlag != null) {
    return Alert(
      level: AlertLevel.serious,
      redFlag: redFlag,
      medicines: medicines,
      frequency: frequency,
      nextStep: 'Seek medical attention today. If it is severe or sudden, call 112.',
    );
  }

  final classes = known.map(classifyFrequency).toSet();
  if (classes.contains(FrequencyClass.rare)) {
    return Alert(
      level: AlertLevel.rare,
      medicines: medicines,
      frequency: frequency,
      nextStep: 'Tell your doctor or pharmacist about this symptom.$strong',
    );
  }
  if (classes.contains(FrequencyClass.common)) {
    return Alert(
      level: AlertLevel.common,
      medicines: medicines,
      frequency: frequency,
      nextStep: 'Keep recording it. If it gets worse or does not go away, '
          'talk to your doctor or pharmacist.$strong',
    );
  }
  return Alert(
    level: AlertLevel.unknown,
    medicines: medicines,
    frequency: frequency,
    nextStep: 'Not enough information. Keep recording it and mention it to '
        'your doctor or pharmacist.$strong',
  );
}

/// The most important level in a list of symptoms (for the top banner).
AlertLevel? mostSerious(Iterable<SymptomResult> symptoms) {
  AlertLevel? worst;
  for (final s in symptoms) {
    final level = alertFor(s).level;
    if (worst == null || level.index < worst.index) worst = level;
  }
  return worst;
}
