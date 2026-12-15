import 'report.dart';

/// WEEK 5 — Answer of the backend for GET /drugs/{name}/side-effects
///
/// {"query": "asprin", "matched_drug": "aspirin", "typo_corrected": true,
///  "count": 70, "side_effects": [{"side_effect": "Nausea",
///  "frequency": "common", "freq_lower": 0.01, "freq_upper": 1.0}, ...]}
class DrugInfo {
  final String query; // what the user typed
  final String matchedDrug; // name in the SIDER database
  final bool typoCorrected; // true if the backend fixed a spelling mistake
  final int count; // number of known side effects (all, not only the ones sent)
  final List<KnownSideEffect> sideEffects;

  const DrugInfo({
    required this.query,
    required this.matchedDrug,
    required this.typoCorrected,
    required this.count,
    required this.sideEffects,
  });

  factory DrugInfo.fromJson(Map<String, dynamic> json) => DrugInfo(
        query: json['query'] as String? ?? '',
        matchedDrug: json['matched_drug'] as String,
        typoCorrected: json['typo_corrected'] as bool? ?? false,
        count: json['count'] as int? ?? 0,
        sideEffects: (json['side_effects'] as List<dynamic>? ?? [])
            .map((e) => KnownSideEffect.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class KnownSideEffect {
  final String name; // e.g. "Nausea"
  final String frequency; // e.g. "common", "2%", "unknown"
  final double? freqLower;
  final double? freqUpper;

  const KnownSideEffect({
    required this.name,
    required this.frequency,
    this.freqLower,
    this.freqUpper,
  });

  factory KnownSideEffect.fromJson(Map<String, dynamic> json) => KnownSideEffect(
        name: json['side_effect'] as String,
        frequency: json['frequency'] as String? ?? 'unknown',
        freqLower: (json['freq_lower'] as num?)?.toDouble(),
        freqUpper: (json['freq_upper'] as num?)?.toDouble(),
      );

  /// Same data in the form the alert rules use, so the medicine detail
  /// screen can colour it as common / rare with the same rules.
  DrugMatch toMatch(String drug) => DrugMatch(
        drug: drug,
        known: true,
        frequency: frequency,
        freqLower: freqLower,
        freqUpper: freqUpper,
      );
}
