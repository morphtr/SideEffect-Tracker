import 'package:material_ui/material_ui.dart';

import '../logic/alert_rules.dart';
import '../models/report.dart';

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
