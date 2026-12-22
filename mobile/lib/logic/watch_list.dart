import '../data/symptom_presets.dart';
import '../models/drug_info.dart';
import 'alert_rules.dart';

/// "What to watch for" on the medicine screen: the side effects of this
/// medicine (SIDER 4.1) that a patient can notice and log with the diary
/// buttons, most frequent first. Nothing is invented: only the database
/// entries whose term is one of the diary buttons are used.
class WatchItem {
  const WatchItem({required this.label, required this.term, required this.howOften});

  final String label; // diary button text, e.g. "Stomach pain"
  final String term; // SIDER term, e.g. "Abdominal pain"
  final String howOften; // "57.5%", "common", "rare", "listed"
}

List<WatchItem> watchList(DrugInfo info, {int max = 5}) {
  final terms = {for (final (_, t) in symptomPresets) t.toLowerCase(): t};
  final found = <KnownSideEffect, FrequencyClass>{};
  for (final e in info.sideEffects) {
    if (terms.containsKey(e.name.toLowerCase())) {
      found[e] = classifyFrequency(e.toMatch(info.matchedDrug));
    }
  }
  final sorted = found.keys.toList()
    ..sort((a, b) {
      final byClass = found[a]!.index.compareTo(found[b]!.index); // common, rare, unknown
      if (byClass != 0) return byClass;
      return (b.freqLower ?? b.freqUpper ?? -1).compareTo(a.freqLower ?? a.freqUpper ?? -1);
    });
  return [
    for (final e in sorted.take(max))
      WatchItem(
        label: presetLabel(terms[e.name.toLowerCase()]!),
        term: terms[e.name.toLowerCase()]!,
        howOften: e.frequency.endsWith('%')
            ? e.frequency
            : switch (found[e]!) {
                FrequencyClass.common => 'common',
                FrequencyClass.rare => 'rare',
                FrequencyClass.unknown => 'listed',
              },
      ),
  ];
}
