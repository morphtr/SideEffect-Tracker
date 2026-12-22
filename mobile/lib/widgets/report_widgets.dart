import 'package:material_ui/material_ui.dart';

import '../logic/alert_rules.dart';
import '../models/diary_entry.dart';
import '../models/report.dart';
import 'body_map.dart';

/// Colour and icon for each alert level (used on the report screen).
class AlertStyle {
  final Color color;
  final IconData icon;
  const AlertStyle(this.color, this.icon);
}

AlertStyle styleFor(AlertLevel level) {
  switch (level) {
    case AlertLevel.seeDoctor:
      return const AlertStyle(Color(0xFFC62828), Icons.local_hospital);
    case AlertLevel.rare:
      return const AlertStyle(Color(0xFFEF6C00), Icons.warning_amber);
    case AlertLevel.knownUnknownFrequency:
      return const AlertStyle(Color(0xFFF9A825), Icons.info_outline);
    case AlertLevel.common:
      return const AlertStyle(Color(0xFF2E7D32), Icons.check_circle_outline);
    case AlertLevel.notKnown:
      return const AlertStyle(Color(0xFF546E7A), Icons.help_outline);
  }
}

/// One symptom with its alert: coloured icon, name, rule title, message.
class SymptomTile extends StatelessWidget {
  const SymptomTile({super.key, required this.symptom});

  final SymptomResult symptom;

  @override
  Widget build(BuildContext context) {
    final alert = alertFor(symptom);
    final style = styleFor(alert.level);
    final showOwnWords =
        symptom.term != null && symptom.term!.toLowerCase() != symptom.text.toLowerCase();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: style.color, width: 4)),
        color: style.color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(style.icon, color: style.color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  symptom.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                if (showOwnWords)
                  Text('you wrote: "${symptom.text}"',
                      style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  alert.title,
                  style: TextStyle(color: style.color, fontWeight: FontWeight.w600),
                ),
                Text(alert.message),
                // Week 6: real-world reports from openFDA (Student 1).
                for (final m in symptom.knownMatches)
                  if (m.openfdaReports != null && m.openfdaReports! > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'openFDA: ${m.openfdaReports} reports with ${m.drug}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner at the top of a report: the most serious alert, in one line.
class SummaryBanner extends StatelessWidget {
  const SummaryBanner({super.key, required this.symptoms});

  final List<SymptomResult> symptoms;

  @override
  Widget build(BuildContext context) {
    final worst = mostSerious(symptoms);
    final String text;
    if (worst == null) {
      text = 'No symptoms found.';
    } else if (worst == AlertLevel.seeDoctor) {
      text = 'Warning sign found: please see a doctor today.';
    } else if (worst == AlertLevel.rare) {
      text = 'A rare side effect was found: tell your doctor or pharmacist.';
    } else {
      text = 'No warning signs. Keep writing your diary.';
    }
    final style = styleFor(worst ?? AlertLevel.common);

    return Container(
      decoration: BoxDecoration(
        color: style.color,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(style.icon, color: Colors.white, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

/// The alert rules table, shown from the (i) button on the report screen.
/// Same content as docs/alert_rules.md.
void showAlertRulesDialog(BuildContext context) {
  const rows = [
    (AlertLevel.seeDoctor, 'Red-flag symptom: chest pain, difficulty breathing, '
        'severe allergic reaction', 'See a doctor today (112 if severe)'),
    (AlertLevel.rare, 'Known side effect, rare (< 1 in 100)',
        'Tell your doctor or pharmacist'),
    (AlertLevel.knownUnknownFrequency, 'Known side effect, frequency not reported',
        'Tell your doctor if it continues'),
    (AlertLevel.common, 'Known side effect, common (>= 1 in 100)',
        'Usually not dangerous; tell your doctor if it gets worse'),
    (AlertLevel.notKnown, 'Not a side effect of your medicines',
        'May have another cause; see a doctor if it does not go away'),
  ];

  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Alert rules'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Checked from top to bottom; the first rule that fits is used.'),
            const SizedBox(height: 12),
            for (final (level, condition, action) in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(styleFor(level).icon, color: styleFor(level).color),
                title: Text(condition),
                subtitle: Text(action),
              ),
            const SizedBox(height: 8),
            const Text(
              'This app is an educational prototype, not medical advice.',
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}


/// Short name of each alert level (chart legend).
String levelLabel(AlertLevel level) {
  switch (level) {
    case AlertLevel.seeDoctor:
      return 'See a doctor';
    case AlertLevel.rare:
      return 'Rare';
    case AlertLevel.knownUnknownFrequency:
      return 'Known';
    case AlertLevel.common:
      return 'Common';
    case AlertLevel.notKnown:
      return 'Not a side effect';
  }
}

/// Week 6: one coloured bar that shows how many symptoms are in each
/// alert level, with a legend underneath.
class AlertLevelChart extends StatelessWidget {
  const AlertLevelChart({super.key, required this.symptoms});

  final List<SymptomResult> symptoms;

  @override
  Widget build(BuildContext context) {
    final counts = <AlertLevel, int>{};
    for (final s in symptoms) {
      final level = alertFor(s).level;
      counts[level] = (counts[level] ?? 0) + 1;
    }
    final levels = AlertLevel.values.where(counts.containsKey).toList();
    if (levels.isEmpty) return const SizedBox.shrink();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${symptoms.length} symptom${symptoms.length == 1 ? '' : 's'} by alert level',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 14,
                child: Row(
                  children: [
                    for (final l in levels)
                      Expanded(flex: counts[l]!, child: Container(color: styleFor(l).color)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final l in levels)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: styleFor(l).color, shape: BoxShape.circle)),
                    const SizedBox(width: 4),
                    Text('${levelLabel(l)} (${counts[l]})',
                        style: Theme.of(context).textTheme.bodySmall),
                  ]),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Week 6: says who found the symptoms: Gemini, or the offline fallback.
class SourceBanner extends StatelessWidget {
  const SourceBanner({super.key, required this.gemini});

  final bool gemini;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: gemini ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(gemini ? Icons.auto_awesome : Icons.cloud_off,
              color: gemini ? scheme.primary : scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gemini
                  ? 'Analysed by Gemini AI (Student 2) + SIDER and openFDA data (Student 1)'
                  : 'Gemini is not available (no API key or internet). Symptoms were '
                      'found with a simple word list; SIDER data is still real.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while the note is being analysed.
class AnalysingCard extends StatelessWidget {
  const AnalysingCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Analysing your note...'),
          ],
        ),
      ),
    );
  }
}

/// A friendly message with an icon and an optional button.
class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, color: scheme.primary, size: 28),
            ),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}


/// A small number + label box (report summary).
class StatBox extends StatelessWidget {
  const StatBox({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w700, color: scheme.primary)),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Week 6: bar chart of the intensity of the last 7 notes (oldest left).
class IntensityChart extends StatelessWidget {
  const IntensityChart({super.key, required this.entries});

  final List<DiaryEntry> entries; // newest first

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final shown = entries.where((e) => e.intensity != null).take(7).toList().reversed.toList();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Symptom intensity', style: Theme.of(context).textTheme.titleSmall),
            Text('Last ${shown.length} notes (1-10)', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Save notes with an intensity to see the chart.')),
              )
            else
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final e in shown)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('${e.intensity}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Container(
                                height: 100 * e.intensity! / 10,
                                decoration: BoxDecoration(
                                  color: intensityColor(e.intensity!),
                                  borderRadius:
                                      const BorderRadius.vertical(top: Radius.circular(6)),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('${e.date.day} ${_months[e.date.month - 1]}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.clip),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
