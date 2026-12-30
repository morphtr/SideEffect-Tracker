import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../logic/alert_rules.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';

/// Colours and icon for each result category (report cards, legend).
class AlertStyle {
  final Color color; // text / icon
  final Color background; // card
  final IconData icon;
  const AlertStyle(this.color, this.background, this.icon);
}

AlertStyle styleFor(AlertLevel level) => switch (level) {
      AlertLevel.serious =>
        const AlertStyle(AppColors.serious, AppColors.seriousSoft, Icons.gpp_maybe_outlined),
      AlertLevel.common =>
        const AlertStyle(AppColors.common, AppColors.commonSoft, Icons.info_outline),
      AlertLevel.rare =>
        const AlertStyle(AppColors.rare, AppColors.rareSoft, Icons.warning_amber_rounded),
      AlertLevel.unknown =>
        const AlertStyle(AppColors.unknown, AppColors.unknownSoft, Icons.help_outline),
    };

/// Colour of a 1-10 intensity: green (mild), orange, red (strong).
Color intensityColor(int value) {
  if (value <= 3) return AppColors.common;
  if (value <= 6) return AppColors.rare;
  return AppColors.serious;
}

/// Small "5/10" badge.
class IntensityBadge extends StatelessWidget {
  const IntensityBadge({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final color = intensityColor(value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text('$value/10',
          style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
    );
  }
}

/// One result card. Always visible: category, symptom name and what to do.
/// "Show details" opens the facts: related medicine, how common, the severity
/// the user reported and openFDA reports.
class ResultCard extends StatefulWidget {
  const ResultCard({super.key, required this.symptom, this.intensity, this.label});

  final SymptomResult symptom;
  final int? intensity;

  /// Name to show (e.g. the button text "Stomach pain"); default: SIDER term.
  final String? label;

  @override
  State<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<ResultCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final symptom = widget.symptom;
    final intensity = widget.intensity;
    final alert = alertFor(symptom, intensity: intensity);
    final style = styleFor(alert.level);
    final name = widget.label ?? symptom.displayName;
    final ownWords = symptom.text.toLowerCase() != name.toLowerCase() &&
            symptom.text.toLowerCase() != (symptom.term ?? '').toLowerCase()
        ? symptom.text
        : null;
    final serious = alert.level == AlertLevel.serious;
    final reports = [
      for (final m in symptom.knownMatches)
        if (m.openfdaReports != null && m.openfdaReports! > 0)
          '${m.openfdaReports} with ${capitalize(m.drug)}',
    ];
    final text = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        // Serious cards are tinted red so they stand out; the others stay white.
        color: serious ? style.background : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: serious ? Border.all(color: style.color.withValues(alpha: 0.35), width: 1.5) : null,
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(style.icon,
                  size: 44,
                  color: serious ? Colors.white : style.color,
                  background: serious ? AppColors.seriousStrong : style.background),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(alert.title,
                        style: text.labelMedium
                            ?.copyWith(color: style.color, fontWeight: FontWeight.w600)),
                    Text(name, style: text.titleLarge),
                    if (ownWords != null)
                      Text('You wrote: "$ownWords"',
                          style: text.bodySmall?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              if (intensity != null) IntensityBadge(value: intensity),
            ],
          ),
          if (symptom.matches.isNotEmpty) ...[
            const SizedBox(height: 12),
            _PerMedicine(symptom: symptom),
          ],
          const SizedBox(height: 12),
          Text.rich(TextSpan(children: [
            TextSpan(
                text: 'Next step: ',
                style: TextStyle(fontWeight: FontWeight.w700, color: style.color)),
            TextSpan(text: alert.nextStep),
          ])),
          if (_open) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
            _Row('Possibly related medicine', alert.medicines),
            _Row('How common', alert.frequency),
            if (intensity != null) _Row('Your severity', '$intensity / 10'),
            // Week 6: real-world reports from openFDA (Student 1).
            if (reports.isNotEmpty) _Row('openFDA reports', reports.join(', ')),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  foregroundColor: serious ? style.color : AppColors.teal),
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20),
              label: Text(_open ? 'Hide details' : 'Show details'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Combined check: the symptom against EACH of the user's medicines, so the
/// user sees "is it from X or from Y?". Listed for 2 or more: highlighted.
class _PerMedicine extends StatelessWidget {
  const _PerMedicine({required this.symptom});

  final SymptomResult symptom;

  static (String, Color) _verdict(DrugMatch m) {
    if (!m.known) return ('Not listed', AppColors.muted);
    final f = m.frequency;
    final pct = (f != null && f.endsWith('%')) ? ' ($f)' : '';
    return switch (classifyFrequency(m)) {
      FrequencyClass.common => ('Common$pct', AppColors.common),
      FrequencyClass.rare => ('Rare$pct', AppColors.rare),
      FrequencyClass.unknown => ('Listed, how often not known', AppColors.unknown),
    };
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final known = symptom.knownMatches.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.raised.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final m in symptom.matches)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              // Name left, verdict right; on a narrow phone both may wrap,
              // but a word is never broken letter by letter.
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.medication, size: 16, color: _verdict(m).$2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: Text(capitalize(m.drug), style: text.bodyMedium, softWrap: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 6,
                  child: Text(_verdict(m).$1,
                      textAlign: TextAlign.right,
                      style: text.bodySmall
                          ?.copyWith(color: _verdict(m).$2, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          if (known >= 2)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                const Icon(Icons.join_inner, size: 16, color: AppColors.rare),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Listed for $known of your medicines: tell your doctor.',
                      style: text.bodySmall
                          ?.copyWith(color: AppColors.rare, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// One tap calls 112 (opens the phone's dialer).
class Call112Button extends StatelessWidget {
  const Call112Button({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.seriousStrong,
        minimumSize: compact ? const Size(0, 38) : const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      onPressed: () async {
        // A computer cannot call: show a message instead of a "pick an app"
        // window. On a phone (app or mobile browser) the dialer opens.
        final phone = defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;
        final ok = phone && await launchUrl(Uri(scheme: 'tel', path: '112'));
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Call 112 from your phone.')));
        }
      },
      icon: const Icon(Icons.call),
      label: const Text('Call 112'),
    );
  }
}

/// History of the report's symptoms: a summary sentence per symptom and the
/// highest severity per day for the last 14 days.
class SymptomHistoryPanel extends StatelessWidget {
  const SymptomHistoryPanel({super.key, required this.lines, required this.days});

  /// (symptom name, sentence)
  final List<(String, String)> lines;

  /// (day, highest severity 0-10), oldest first.
  final List<(DateTime, int)> days;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const barArea = 90.0;
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.timeline, size: 20, color: AppColors.teal),
            const SizedBox(width: 10),
            Text('Your history', style: text.titleMedium),
          ]),
          const SizedBox(height: 10),
          for (final (name, sentence) in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$name: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: sentence),
                  ]),
                  style: text.bodySmall),
            ),
          const SizedBox(height: 8),
          Text('Severity of these symptoms, last ${days.length} days',
              style: text.bodySmall?.copyWith(color: AppColors.muted)),
          const SizedBox(height: 10),
          SizedBox(
            height: barArea + 22,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Semantics(
                      label: '${friendlyDate(days[i].$1)}: '
                          '${days[i].$2 == 0 ? 'nothing recorded' : 'severity ${days[i].$2} of 10'}',
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            height: days[i].$2 == 0 ? 3 : barArea * days[i].$2 / 10,
                            decoration: BoxDecoration(
                              color:
                                  days[i].$2 == 0 ? AppColors.raised : intensityColor(days[i].$2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 16,
                            child: Text(
                              (days.length - 1 - i) % 3 == 0 ? '${days[i].$1.day}' : '',
                              style: text.labelSmall?.copyWith(color: AppColors.muted),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                            ),
                          ),
                        ],
                      ),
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

/// One fact of a result card: small grey label above the value.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall?.copyWith(color: AppColors.muted)),
          Text(value, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
        ],
      ),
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
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.seriousStrong,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(Icons.local_hospital,
                size: 48, color: AppColors.seriousStrong, background: Colors.white),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Seek Medical Attention',
                      style: TextStyle(
                          color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    '${flags.join(', ')} can be a warning sign. Contact a doctor today. '
                    'If it is severe or sudden, call 112.',
                    style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  const Call112Button(),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final (String text, AlertLevel level) = switch (worst) {
      AlertLevel.rare => (
          'A rare side effect was found. Tell your doctor or pharmacist.',
          AlertLevel.rare
        ),
      AlertLevel.common => (
          'Known common side effects found. No warning signs.',
          AlertLevel.common
        ),
      AlertLevel.unknown => (
          'No known side effect of your medicines was found.',
          AlertLevel.unknown
        ),
      _ => ('No symptoms found in this entry.', AlertLevel.unknown),
    };
    final style = styleFor(level);
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        IconTile(style.icon, size: 44, color: style.color, background: style.background),
        const SizedBox(width: 14),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleSmall),
        ),
      ]),
    );
  }
}

/// Quiet footnote under every report: where the data comes from, and the
/// limits. Neutral grey on purpose: in this app green means "common side
/// effect", so the footnote must not look like a result.
class ReportNote extends StatelessWidget {
  const ReportNote({super.key});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.info_outline, size: 16, color: AppColors.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Data: SIDER 4.1, OnSIDES and openFDA; Gemini AI reads your note. '
              'This is not a diagnosis: do not stop or change a medicine without asking '
              'your doctor.',
              style: small,
            ),
          ),
        ],
      ),
    );
  }
}

/// The rules table, from the (i) button on the report screen.
/// Same content as docs/alert_rules.md.
void showAlertRulesDialog(BuildContext context) {
  const rows = [
    (
      AlertLevel.serious,
      'Safety list: chest pain, difficulty breathing, severe '
          'allergic reaction, fainting, seizure, high fever, serious bleeding',
      'Seek medical attention (112 if severe). Shown first, even if the side effect is common.'
    ),
    (
      AlertLevel.common,
      'Known side effect, 1 or more in 100 people',
      'Keep recording; talk to your doctor if it gets worse'
    ),
    (
      AlertLevel.rare,
      'Known side effect, less than 1 in 100 people',
      'Tell your doctor or pharmacist'
    ),
    (
      AlertLevel.unknown,
      'Not listed for your medicines, or no frequency data',
      'Not enough information; mention it to your doctor'
    ),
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
            const Text('How common (SIDER 4.1 and OnSIDES data) and how serious (safety list) '
                'are checked separately.'),
            const SizedBox(height: 8),
            for (final (level, condition, action) in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(styleFor(level).icon, color: styleFor(level).color),
                title: Text(levelTitle(level),
                    style: TextStyle(color: styleFor(level).color, fontWeight: FontWeight.w700)),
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
                ? 'Your description was read by Gemini AI and checked in SIDER, OnSIDES and openFDA.'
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
    return const AppPanel(
      padding: EdgeInsets.all(28),
      child: Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Checking your symptoms...'),
        ],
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
    final textTheme = Theme.of(context).textTheme;
    return AppPanel(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        children: [
          IconTile(icon, size: 64),
          const SizedBox(height: 16),
          Text(title, style: textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(text,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}
