import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../data/turkish_names.dart';
import '../logic/alert_rules.dart';
import '../logic/watch_list.dart';
import '../models/drug_info.dart';
import '../models/drug_safety.dart';
import '../models/medicine.dart';
import '../services/api_client.dart';
import '../utils/date_format.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';
import 'equivalents_screen.dart';

/// WEEK 5 — Real data from the backend: the known side effects of one
/// medicine (SIDER 4.1), split into Common and Rare with the alert rules.
class MedicineDetailScreen extends StatefulWidget {
  const MedicineDetailScreen(
      {super.key, required this.medicine, required this.api, this.onLogSymptom});

  final Medicine medicine;
  final ApiClient api;

  /// "Log a symptom": opens the Daily Diary linked to this medicine.
  final VoidCallback? onLogSymptom;

  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  late Future<DrugInfo?> _future;
  Equivalents? _brands; // stays null if the server has no answer
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _future = widget.api.getDrug(widget.medicine.apiName); // all side effects
    widget.api.getEquivalents(widget.medicine.name).then((e) {
      if (mounted) setState(() => _brands = e);
    }, onError: (_) {});
  }

  void _retry() => setState(() {
        _future = widget.api.getDrug(widget.medicine.apiName);
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.medicine.name)),
      body: FutureBuilder<DrugInfo?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
              EmptyStateCard(
                icon: Icons.cloud_off_outlined,
                title: 'Could not load side effects',
                text: '${snapshot.error}',
                action: OutlinedButton(onPressed: _retry, child: const Text('Try again')),
              ),
            ]);
          }
          final info = snapshot.data;
          if (info == null || info.sideEffects.isEmpty) {
            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
              _MedicineHeader(medicine: widget.medicine),
              const SizedBox(height: 12),
              EmptyStateCard(
                icon: Icons.search_off,
                title: 'No side-effect information found',
                text: 'The drug database has no data for "${widget.medicine.name}". '
                    'This does not mean it has no side effects: ask your pharmacist.',
              ),
            ]);
          }
          return _buildList(info);
        },
      ),
    );
  }

  Widget _buildList(DrugInfo info) {
    bool matches(KnownSideEffect e) => e.name.toLowerCase().contains(_filter.toLowerCase());
    List<KnownSideEffect> inClass(FrequencyClass c) => info.sideEffects
        .where((e) => classifyFrequency(e.toMatch(info.matchedDrug)) == c && matches(e))
        .toList();
    final common = inClass(FrequencyClass.common);
    final rare = inClass(FrequencyClass.rare);
    final unknown = inClass(FrequencyClass.unknown);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        _MedicineHeader(medicine: widget.medicine),
        const SizedBox(height: 16),
        _watchCard(context, info),
        const SizedBox(height: 12),
        _turkeyCard(context, info),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => EquivalentsScreen(name: widget.medicine.name, api: widget.api))),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Other brands'),
        ),
        const SizedBox(height: 20),
        Text('All known side effects', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
            '${info.count} known side effects of ${info.matchedDrug}. '
            'Source: SIDER 4.1 and OnSIDES drug databases.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search, e.g. nausea',
            fillColor: AppColors.surface,
          ),
          onChanged: (v) => setState(() => _filter = v.trim()),
        ),
        const SizedBox(height: 16),
        _Section(
          level: AlertLevel.common,
          title: 'Common Side Effects',
          subtitle: '1 or more in 100 people',
          effects: common,
          initiallyExpanded: true,
        ),
        _Section(
          level: AlertLevel.rare,
          title: 'Rare Side Effects',
          subtitle: 'Less than 1 in 100 people',
          effects: rare,
          initiallyExpanded: true,
        ),
        _Section(
          level: AlertLevel.unknown,
          title: 'Frequency not known',
          subtitle: 'Reported, but the database does not say how often',
          effects: unknown,
        ),
        const SizedBox(height: 8),
        Text(
          'Not everyone gets these side effects. Do not stop or change a medicine '
          'without asking your doctor.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ],
    );
  }
}

/// "What to watch for": what to notice, what to do, when to get help.
extension on _MedicineDetailScreenState {
  Widget _watchCard(BuildContext context, DrugInfo info) {
    final text = Theme.of(context).textTheme;
    final items = watchList(info);
    return AppPanel(
      key: const ValueKey('watch-card'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.visibility_outlined, size: 20, color: AppColors.teal),
            const SizedBox(width: 10),
            Expanded(child: Text('What to watch for', style: text.titleMedium)),
          ]),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Text('None of the diary symptoms is listed for this medicine.',
                style: text.bodySmall?.copyWith(color: AppColors.muted))
          else ...[
            Text('You may notice', style: text.bodySmall?.copyWith(color: AppColors.muted)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final w in items)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.raised,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: w.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    TextSpan(
                        text: '  ${w.howOften}', style: const TextStyle(color: AppColors.muted)),
                  ])),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          _howTo(context, Icons.edit_note, AppColors.teal,
              'If you notice one, write it in your diary. The app checks it against all your medicines.'),
          _howTo(context, Icons.medication_outlined, AppColors.teal,
              'Keep taking it as your doctor said. Do not stop or change the dose on your own.'),
          _howTo(
              context,
              Icons.local_hospital_outlined,
              AppColors.serious,
              'Get help right away (112) for: ${[
                for (final (l, _) in warningPresets) l.toLowerCase()
              ].join(', ')}.'),
          if (widget.onLogSymptom != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onLogSymptom,
                icon: const Icon(Icons.edit_note),
                label: const Text('Log a symptom'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// "In Turkey": the Turkish ingredient name and brands sold there.
  Widget _turkeyCard(BuildContext context, DrugInfo info) {
    final text = Theme.of(context).textTheme;
    final ingredients = _brands?.ingredients ?? [info.matchedDrug];
    final brands = [for (final b in _brands?.exact ?? const <BrandInfo>[]) b.brand];
    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$label: ', style: const TextStyle(color: AppColors.muted)),
              TextSpan(text: value),
            ]),
            style: text.bodySmall,
          ),
        );
    return AppPanel(
      key: const ValueKey('turkey-card'),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.translate, size: 20, color: AppColors.teal),
          const SizedBox(width: 10),
          Expanded(child: Text('In Turkey', style: text.titleMedium)),
        ]),
        const SizedBox(height: 4),
        line('Turkish name', ingredients.map((i) => turkishName(i) ?? i).join(', ')),
        if (brands.isNotEmpty) line('Brands', brands.join(', ')),
      ]),
    );
  }

  Widget _howTo(BuildContext context, IconData icon, Color color, String line) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(line, style: Theme.of(context).textTheme.bodySmall)),
        ]),
      );
}

class _MedicineHeader extends StatelessWidget {
  const _MedicineHeader({required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (medicine.dose != null) (Icons.medication_liquid_outlined, medicine.dose!),
      if (medicine.time != null) (Icons.schedule, 'Take at ${medicine.time}'),
      if (medicine.startDate != null) (Icons.event, 'Started ${formatDate(medicine.startDate!)}'),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final (icon, label) in parts)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: AppColors.pine),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  style:
                      Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500)),
            ),
          ]),
        ),
    ]);
  }
}

/// A foldable white section with the side effects of one frequency class.
class _Section extends StatelessWidget {
  const _Section({
    required this.level,
    required this.title,
    required this.subtitle,
    required this.effects,
    this.initiallyExpanded = false,
  });

  final AlertLevel level;
  final String title;
  final String subtitle;
  final List<KnownSideEffect> effects;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final style = styleFor(level);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          leading: IconTile(style.icon, size: 44, color: style.color, background: style.background),
          title: Text('$title (${effects.length})', style: text.titleMedium),
          subtitle: Text(subtitle, style: text.bodySmall?.copyWith(color: AppColors.muted)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          children: [
            if (effects.isEmpty)
              Align(
                  alignment: Alignment.centerLeft,
                  child: Text('None found in the database.',
                      style: text.bodyMedium?.copyWith(color: AppColors.muted)))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in effects)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: style.background,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                          e.frequency == 'unknown' || e.frequency.isEmpty
                              ? e.name
                              : '${e.name} (${e.frequency})',
                          style: text.bodySmall?.copyWith(color: AppColors.ink)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
