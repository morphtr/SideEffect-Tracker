import '../models/report.dart';

/// WEEK 4 — Alert rules (the same rules are written as a table in
/// docs/alert_rules.md).
///
/// The rules are checked from top to bottom; the first one that fits wins:
///
///   1. Red-flag symptom (chest pain, difficulty breathing,
///      severe allergic reaction)                 -> seeDoctor
///   2. Known side effect, rare (< 1 %)           -> rare
///   3. Known side effect, frequency unknown      -> knownUnknownFrequency
///   4. Known side effect, common (>= 1 %)        -> common
///   5. Not a known side effect of any medicine   -> notKnown
///
/// Rule 1 is checked first on purpose: a red-flag symptom needs a doctor
/// even when it is a "common" side effect of one of the medicines.
enum AlertLevel {
  seeDoctor,
  rare,
  knownUnknownFrequency,
  common,
  notKnown,
}

/// How often a side effect happens, from SIDER's frequency data.
enum FrequencyClass { common, rare, unknown }

/// The result of the rules for one symptom: what to show the user.
class Alert {
  final AlertLevel level;
  final String title;
  final String message;

  const Alert(this.level, this.title, this.message);
}

/// Words that mark a red-flag symptom. We look for them in both the
/// standard term ("Dyspnoea") and the user's own words ("can't breathe").
const redFlagKeywords = <String, List<String>>{
  'Chest pain': [
    'chest pain',
    'chest discomfort',
    'chest tightness',
    'angina',
  ],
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
};

/// Returns the red-flag group ("Chest pain", ...) or null if none.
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
    return number >= commonThreshold
        ? FrequencyClass.common
        : FrequencyClass.rare;
  }
  // 2) No numbers: use the word.
  final word = (match.frequency ?? '').toLowerCase().trim();
  if (['very common', 'common', 'frequent'].contains(word)) {
    return FrequencyClass.common;
  }
  if (['uncommon', 'infrequent', 'rare', 'very rare', 'postmarketing']
      .contains(word)) {
    return FrequencyClass.rare;
  }
  return FrequencyClass.unknown;
}

/// "aspirin (common)" / "ibuprofen (2%)" / "paracetamol"
String _drugLabel(DrugMatch m) {
  final f = m.frequency;
  return (f == null || f.isEmpty || f == 'unknown') ? m.drug : '${m.drug} ($f)';
}

/// Applies the rules to one symptom.
Alert alertFor(SymptomResult symptom) {
  final known = symptom.knownMatches;
  final drugs = known.map(_drugLabel).join(', ');

  // Rule 1: red flags always come first.
  final redFlag = redFlagOf(symptom);
  if (redFlag != null) {
    final also = known.isEmpty ? '' : ' It is a known side effect of $drugs.';
    return Alert(
      AlertLevel.seeDoctor,
      'See a doctor now',
      '$redFlag is a warning sign. Get medical help today; '
          'if it is severe, call 112.$also',
    );
  }

  // Rule 5: not a side effect of any of the user's medicines.
  if (known.isEmpty) {
    return const Alert(
      AlertLevel.notKnown,
      'Not a known side effect',
      'This is not listed as a side effect of your medicines. It may have '
          'another cause. See a doctor if it does not go away.',
    );
  }

  // Rules 2-4: use the most worrying frequency among the medicines.
  // The message names the medicines of that group first, then the others.
  String split(FrequencyClass group) {
    final inGroup = known.where((m) => classifyFrequency(m) == group);
    final others = known.where((m) => classifyFrequency(m) != group);
    final also = others.isEmpty
        ? ''
        : ' Also a side effect of ${others.map(_drugLabel).join(', ')}.';
    return '${inGroup.map(_drugLabel).join(', ')}.$also';
  }

  final classes = known.map(classifyFrequency).toSet();
  if (classes.contains(FrequencyClass.rare)) {
    return Alert(
      AlertLevel.rare,
      'Rare side effect',
      'Known but rare side effect of ${split(FrequencyClass.rare)} '
          'Tell your doctor or pharmacist about it.',
    );
  }
  if (classes.contains(FrequencyClass.unknown)) {
    return Alert(
      AlertLevel.knownUnknownFrequency,
      'Known side effect',
      'Known side effect of ${split(FrequencyClass.unknown)} '
          'How often is not reported; tell your doctor if it continues.',
    );
  }
  return Alert(
    AlertLevel.common,
    'Common side effect',
    'Common side effect of $drugs. Usually not dangerous; '
        'tell your doctor if it gets worse or does not go away.',
  );
}

/// The most serious level in a list of symptoms (for the summary banner).
/// Enum order = seriousness, seeDoctor first.
AlertLevel? mostSerious(Iterable<SymptomResult> symptoms) {
  AlertLevel? worst;
  for (final s in symptoms) {
    final level = alertFor(s).level;
    if (worst == null || level.index < worst.index) worst = level;
  }
  return worst;
}
