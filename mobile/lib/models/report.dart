/// The side-effect report for ONE diary note.
///
/// The shape follows the JSON format proposed to the backend
/// (see docs/api_contract.md):
///
/// {
///   "symptoms": [
///     {
///       "text": "dizzy",            // words from the note
///       "term": "Dizziness",        // standard (MedDRA) term, may be null
///       "matches": [                // one item per medicine of the user
///         {"drug": "aspirin", "known": true, "frequency": "common",
///          "freq_lower": 0.01, "freq_upper": 1.0}
///       ]
///     }
///   ]
/// }
class Report {
  final List<SymptomResult> symptoms;

  const Report({required this.symptoms});

  factory Report.fromJson(Map<String, dynamic> json) => Report(
        symptoms: (json['symptoms'] as List<dynamic>? ?? [])
            .map((s) => SymptomResult.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'symptoms': symptoms.map((s) => s.toJson()).toList(),
      };
}

/// One symptom found in the note, and what we know about it
/// for each of the user's medicines.
class SymptomResult {
  final String text; // as the user wrote it, e.g. "my stomach hurts"
  final String? term; // standard name, e.g. "Abdominal pain" (null = no match)
  final List<DrugMatch> matches;

  const SymptomResult({
    required this.text,
    this.term,
    this.matches = const [],
  });

  /// Name to show on screen: the standard term if we have one.
  String get displayName => term ?? text;

  /// Only the medicines for which this symptom IS a known side effect.
  List<DrugMatch> get knownMatches => matches.where((m) => m.known).toList();

  factory SymptomResult.fromJson(Map<String, dynamic> json) => SymptomResult(
        text: json['text'] as String? ?? '',
        term: json['term'] as String?,
        matches: (json['matches'] as List<dynamic>? ?? [])
            .map((m) => DrugMatch.fromJson(m as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'text': text,
        'term': term,
        'matches': matches.map((m) => m.toJson()).toList(),
      };
}

/// Is the symptom a known side effect of [drug]? If yes, how often?
/// Frequencies come from SIDER as fractions: 0.01 = 1 %, 1.0 = 100 %.
class DrugMatch {
  final String drug;
  final bool known;
  final String? frequency; // e.g. "common", "rare", "2%", "postmarketing"
  final double? freqLower;
  final double? freqUpper;

  /// Week 6: how many real-world reports openFDA has for this pair
  /// (null = not asked, or openFDA could not be reached).
  final int? openfdaReports;

  const DrugMatch({
    required this.drug,
    required this.known,
    this.frequency,
    this.freqLower,
    this.freqUpper,
    this.openfdaReports,
  });

  factory DrugMatch.fromJson(Map<String, dynamic> json) => DrugMatch(
        drug: json['drug'] as String? ?? '',
        known: json['known'] as bool? ?? false,
        frequency: json['frequency'] as String?,
        freqLower: (json['freq_lower'] as num?)?.toDouble(),
        freqUpper: (json['freq_upper'] as num?)?.toDouble(),
        openfdaReports: json['openfda_reports'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'drug': drug,
        'known': known,
        'frequency': frequency,
        'freq_lower': freqLower,
        'freq_upper': freqUpper,
        'openfda_reports': openfdaReports,
      };
}
