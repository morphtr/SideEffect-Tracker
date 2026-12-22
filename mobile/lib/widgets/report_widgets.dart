import 'package:material_ui/material_ui.dart';

import '../logic/alert_rules.dart';
import '../models/report.dart';

/// Colours and icon for each result category (report cards, legend).
class AlertStyle {
  final Color color; // text / icon
  final Color background; // card
  final IconData icon;
  const AlertStyle(this.color, this.background, this.icon);
}

AlertStyle styleFor(AlertLevel level) => switch (level) {
      AlertLevel.serious =>
        const AlertStyle(Color(0xFFB3261E), Color(0xFFFDECEC), Icons.gpp_maybe_outlined),
      AlertLevel.common =>
        const AlertStyle(Color(0xFF1B7A3D), Color(0xFFE6F4EA), Icons.info_outline),
      AlertLevel.rare =>
        const AlertStyle(Color(0xFF9A5B00), Color(0xFFFFF4DC), Icons.warning_amber_rounded),
      AlertLevel.unknown =>
        const AlertStyle(Color(0xFF4F5B62), Color(0xFFEEF1F3), Icons.help_outline),
    };

/// Colour of a 1-10 intensity: green (mild), orange, red (strong).
Color intensityColor(int value) {
  if (value <= 3) return const Color(0xFF2E7D32);
  if (value <= 6) return const Color(0xFFEF6C00);
  return const Color(0xFFC62828);
}

/// Small "5/10" badge.
class IntensityBadge extends StatelessWidget {
  const IntensityBadge({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final color = intensityColor(value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text('$value/10',
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

/// One result card: symptom, category, related medicine, frequency,
/// the severity the user reported and the next step.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.symptom, this.intensity, this.label});

  final SymptomResult symptom;
  final int? intensity;

  /// Name to show (e.g. the button text "Stomach pain"); default: SIDER term.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final alert = alertFor(symptom, intensity: intensity);
    final style = styleFor(alert.level);
    final name = label ?? symptom.displayName;
    final ownWords = symptom.text.toLowerCase() != name.toLowerCase() &&
            symptom.text.toLowerCase() != (symptom.term ?? '').toLowerCase()
        ? symptom.text
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(style.icon, color: style.color, size: 22),
            const SizedBox(width: 8),
            Text(alert.title,
                style: TextStyle(color: style.color, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          if (ownWords != null)
            Text('You wrote: "$ownWords"', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          _Row('Possibly related medicine', alert.medicines),
          _Row('How common', alert.frequency),
          if (intensity != null) _Row('Your severity', '$intensity / 10'),
          // Week 6: real-world reports from openFDA (Student 1).
          for (final m in symptom.knownMatches)
            if (m.openfdaReports != null && m.openfdaReports! > 0)
              _Row('openFDA', '${m.openfdaReports} reports with ${capitalize(m.drug)}'),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.arrow_forward, size: 18, color: style.color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Next step: ${alert.nextStep}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
        TextSpan(text: value),
      ])),
    );
  }
}

/// Big banner at the top of a report. Red "Seek Medical Attention" when a
/// serious symptom was found, otherwise a calm summary.
class ReportSummary extends StatelessWidget {
  const ReportSummary({super.key, required this.symptoms});

  final List<SymptomResult> symptoms;

  @override
  Widget build(BuildContext context) {
    final worst = mostSerious(symptoms);
    if (worst == AlertLevel.serious) {
      final flags = {
        for (final s in symptoms)
          if (redFlagOf(s) != null) redFlagOf(s)!,
      };
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFB3261E),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.local_hospital, color: Colors.white, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Seek Medical Attention',
                      style: TextStyle(
                          color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                    '${flags.join(', ')} can be a warning sign. Contact a doctor today. '
                    'If it is severe or sudden, call 112.',
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final (String text, AlertLevel level) = switch (worst) {
      AlertLevel.rare => ('A rare side effect was found. Tell your doctor or pharmacist.',
          AlertLevel.rare),
      AlertLevel.common => ('Known common side effects found. No warning signs.',
          AlertLevel.common),
      AlertLevel.unknown => ('No known side effect of your medicines was found.',
          AlertLevel.unknown),
      _ => ('No symptoms found in this entry.', AlertLevel.unknown),
    };
    final style = styleFor(level);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: style.color.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Icon(style.icon, color: style.color, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text,
              style: TextStyle(color: style.color, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// Fixed note under every report: what the colours mean, and the limits.
class ReportNote extends StatelessWidget {
  const ReportNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'Colours show how common a side effect is; red shows a safety warning. '
      'Green does not mean the symptom is harmless. This app does not give a '
      'diagnosis. Do not stop or change a medicine without asking your doctor.',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

/// The rules table, from the (i) button on the report screen.
/// Same content as docs/alert_rules.md.
void showAlertRulesDialog(BuildContext context) {
  const rows = [
    (AlertLevel.serious, 'Safety list: chest pain, difficulty breathing, severe '
        'allergic reaction, fainting, seizure, serious bleeding',
        'Seek medical attention (112 if severe). Shown first, even if the side effect is common.'),
    (AlertLevel.common, 'Known side effect, 1 or more in 100 people',
        'Keep recording; talk to your doctor if it gets worse'),
    (AlertLevel.rare, 'Known side effect, less than 1 in 100 people',
        'Tell your doctor or pharmacist'),
    (AlertLevel.unknown, 'Not listed for your medicines, or no frequency data',
        'Not enough information; mention it to your doctor'),
  ];

  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('How results are sorted'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('How common (SIDER 4.1 data) and how serious (safety list) '
                'are checked separately.'),
            const SizedBox(height: 8),
            for (final (level, condition, action) in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(styleFor(level).icon, color: styleFor(level).color),
                title: Text(levelTitle(level),
                    style: TextStyle(
                        color: styleFor(level).color, fontWeight: FontWeight.w700)),
                subtitle: Text('$condition.\n$action.'),
              ),
            const SizedBox(height: 8),
            const Text(
              'Educational prototype, not medical advice.',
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

/// One small line that says how the description was read: by Gemini, or
/// by the offline word list (when Gemini is not available).
class SourceLine extends StatelessWidget {
  const SourceLine({super.key, required this.gemini});

  final bool gemini;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(gemini ? Icons.auto_awesome : Icons.cloud_off, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            gemini
                ? 'Your description was read by Gemini AI and checked in SIDER and openFDA.'
                : 'Gemini is not available: your description was read with the offline word list.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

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
            Text('Checking your symptoms...'),
          ],
        ),
      ),
    );
  }
}

/// A friendly message with an icon and an optional button
/// (used on empty screens, to say what to do next).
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
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, color: scheme.primary, size: 32),
            ),
            const SizedBox(height: 14),
            Text(title,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
