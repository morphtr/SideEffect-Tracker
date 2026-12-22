import 'package:material_ui/material_ui.dart';

import '../logic/alert_rules.dart';
import '../models/drug_info.dart';
import '../models/medicine.dart';
import '../services/api_client.dart';
import '../utils/date_format.dart';
import '../widgets/report_widgets.dart';

/// WEEK 5 — Real data from the backend: the known side effects of one
/// medicine (SIDER 4.1), split into Common and Rare with the alert rules.
class MedicineDetailScreen extends StatefulWidget {
  const MedicineDetailScreen(
      {super.key, required this.medicine, required this.api});

  final Medicine medicine;
  final ApiClient api;

  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  late Future<DrugInfo?> _future;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _future = widget.api.getDrug(widget.medicine.apiName); // all side effects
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
            return ListView(padding: const EdgeInsets.all(16), children: [
              EmptyStateCard(
                icon: Icons.cloud_off_outlined,
                title: 'Could not load side effects',
                text: '${snapshot.error}',
                action: OutlinedButton(
                    onPressed: _retry, child: const Text('Try again')),
              ),
            ]);
          }
          final info = snapshot.data;
          if (info == null || info.sideEffects.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              _MedicineHeader(medicine: widget.medicine),
              const SizedBox(height: 12),
              EmptyStateCard(
                icon: Icons.search_off,
                title: 'No side-effect information found',
                text: 'The SIDER 4.1 drug database has no side-effect data for '
                    '"${widget.medicine.name}". This does not mean it has no side '
                    'effects: ask your pharmacist.',
              ),
            ]);
          }
          return _buildList(info);
        },
      ),
    );
  }

  Widget _buildList(DrugInfo info) {
    bool matches(KnownSideEffect e) =>
        e.name.toLowerCase().contains(_filter.toLowerCase());
    List<KnownSideEffect> inClass(FrequencyClass c) => info.sideEffects
        .where((e) =>
            classifyFrequency(e.toMatch(info.matchedDrug)) == c && matches(e))
        .toList();
    final common = inClass(FrequencyClass.common);
    final rare = inClass(FrequencyClass.rare);
    final unknown = inClass(FrequencyClass.unknown);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        _MedicineHeader(medicine: widget.medicine),
        const SizedBox(height: 12),
        Text('${info.count} known side effects of ${info.matchedDrug}. '
            'Source: SIDER 4.1 drug database.'),
        const SizedBox(height: 10),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search, e.g. nausea',
            isDense: true,
          ),
          onChanged: (v) => setState(() => _filter = v.trim()),
        ),
        const SizedBox(height: 12),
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
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _MedicineHeader extends StatelessWidget {
  const _MedicineHeader({required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (medicine.dose != null) medicine.dose!,
      if (medicine.time != null) 'Take at ${medicine.time}',
      if (medicine.startDate != null)
        'Started ${formatDate(medicine.startDate!)}',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(parts.join(' · '),
        style: Theme.of(context).textTheme.titleSmall);
  }
}

/// A coloured, foldable list of side effects of one frequency class.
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: initiallyExpanded,
            leading: Icon(style.icon, color: style.color),
            title: Text('$title (${effects.length})',
                style: TextStyle(
                    color: style.color,
                    fontWeight: FontWeight.w700,
                    fontSize: 17)),
            subtitle: Text(subtitle),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              if (effects.isEmpty)
                const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('None found in the database.'))
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in effects)
                      Chip(
                        backgroundColor: Colors.white,
                        label: Text(
                            e.frequency == 'unknown' || e.frequency.isEmpty
                                ? e.name
                                : '${e.name} (${e.frequency})'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
