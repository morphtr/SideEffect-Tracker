import '../models/medicine.dart';
import '../models/user_profile.dart';

/// Our profile names -> words the backend searches in the drug label.
/// The other names (e.g. "Kidney disease") are known there as they are.
const _labelWords = {
  'Asthma / COPD': ['asthma', 'COPD'],
  'Thyroid disorder': ['thyroid'],
};

/// The chronic conditions in the words of POST /pre-check-drug.
List<String> conditionsForCheck(UserProfile p) => [
      for (final c in p.conditions) ...(_labelWords[c] ?? [c])
    ];

/// The profile name again, for the result ("asthma" -> "Asthma / COPD").
String conditionName(String sent) {
  for (final e in _labelWords.entries) {
    if (e.value.contains(sent)) return e.key;
  }
  return sent;
}

/// The saved medicine with exactly this name, or null.
Medicine? sameMedicine(String typed, List<Medicine> medicines) {
  final name = typed.trim().toLowerCase();
  for (final m in medicines) {
    if (m.name.trim().toLowerCase() == name) return m;
  }
  return null;
}
