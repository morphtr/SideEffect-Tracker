/// WEEK 6: answers of Student 1's two new endpoints:
/// POST /pre-check-drug and GET /drugs/{name}/equivalents.
library;

enum WarningKind { allergy, condition, interaction }

/// One reason to ask a doctor or pharmacist first.
class SafetyWarning {
  const SafetyWarning({
    required this.kind,
    required this.high,
    required this.subject,
    required this.ingredient,
    required this.message,
    this.excerpt = '',
    this.source = '',
  });

  final WarningKind kind;
  final bool high; // "high" severity (otherwise "moderate")
  final String subject; // the allergy, condition or other medicine
  final String ingredient;
  final String message;
  final String excerpt; // short quote from the official label ('' = none)
  final String source;

  factory SafetyWarning.fromJson(WarningKind kind, Map<String, dynamic> json) => SafetyWarning(
        kind: kind,
        high: json['severity'] == 'high',
        subject: (json['allergy'] ?? json['condition'] ?? json['other_medicine'] ?? '') as String,
        ingredient: json['ingredient'] as String? ?? '',
        message: json['message'] as String? ?? '',
        excerpt: json['excerpt'] as String? ?? '',
        source: json['source'] as String? ?? '',
      );
}

enum RiskLevel { high, moderate, low, unknown }

class DrugCheck {
  const DrugCheck({
    required this.query,
    required this.name,
    required this.ingredients,
    required this.risk,
    required this.labelChecked,
    required this.warnings,
  });

  final String query; // what the user typed
  final String name; // brand or ingredient it was recognised as
  final List<String> ingredients;
  final RiskLevel risk;

  /// False = the official label could not be read (no internet, or no US label).
  final bool labelChecked;
  final List<SafetyWarning> warnings;

  factory DrugCheck.fromJson(Map<String, dynamic> json) {
    List<SafetyWarning> read(String key, WarningKind kind) => [
          for (final w in (json[key] as List<dynamic>? ?? []))
            SafetyWarning.fromJson(kind, w as Map<String, dynamic>),
        ];
    final query = json['candidate_drug'] as String? ?? '';
    return DrugCheck(
      query: query,
      name: (json['matched_brand'] ?? json['resolved_ingredient'] ?? query) as String,
      ingredients: (json['ingredients'] as List<dynamic>? ?? []).cast<String>(),
      // A level this app does not know must never look like "no conflict".
      risk: RiskLevel.values.asNameMap()[json['risk_level']] ?? RiskLevel.unknown,
      labelChecked: json['fda_label_checked'] as bool? ?? false,
      warnings: [
        ...read('allergy_warnings', WarningKind.allergy),
        ...read('interaction_warnings', WarningKind.interaction),
        ...read('condition_warnings', WarningKind.condition),
      ],
    );
  }
}

class BrandInfo {
  const BrandInfo({required this.brand, required this.ingredients, this.category});

  final String brand;
  final List<String> ingredients;
  final String? category;

  factory BrandInfo.fromJson(Map<String, dynamic> json) => BrandInfo(
        brand: json['brand'] as String,
        ingredients: (json['ingredients'] as List<dynamic>? ?? []).cast<String>(),
        category: json['category'] as String?,
      );
}

class Equivalents {
  const Equivalents({
    required this.ingredients,
    required this.isCombination,
    required this.exact,
    required this.shared,
  });

  final List<String> ingredients;
  final bool isCombination;

  /// Exactly the same active ingredient(s).
  final List<BrandInfo> exact;

  /// Shares the main ingredient only: NOT a substitute.
  final List<BrandInfo> shared;

  factory Equivalents.fromJson(Map<String, dynamic> json) {
    List<BrandInfo> read(String key) => [
          for (final b in (json[key] as List<dynamic>? ?? []))
            BrandInfo.fromJson(b as Map<String, dynamic>),
        ];
    return Equivalents(
      ingredients: (json['ingredients'] as List<dynamic>? ?? []).cast<String>(),
      isCombination: json['is_combination'] as bool? ?? false,
      exact: read('exact_equivalents'),
      shared: read('shared_ingredient_brands'),
    );
  }
}
