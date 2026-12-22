import 'package:material_ui/material_ui.dart';

import '../logic/alert_rules.dart';
import '../models/drug_info.dart';
import '../models/medicine.dart';
import '../services/api_client.dart';

/// WEEK 5 — Real data from the backend: all known side effects of one
/// medicine (SIDER), coloured as common / rare with the Week 4 rules.
class MedicineDetailScreen extends StatefulWidget {
  const MedicineDetailScreen({super.key, required this.medicine, required this.api});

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
            return _Message(
              icon: Icons.cloud_off_outlined,
              text: '${snapshot.error}',
              onRetry: _retry,
            );
          }
          final info = snapshot.data;
          if (info == null) {
            return const _Message(
              icon: Icons.search_off,
              text: 'This medicine is not in the drug database.',
            );
          }
          return _buildList(info);
        },
      ),
    );
  }

  Widget _buildList(DrugInfo info) {
    final shown = info.sideEffects
        .where((e) => e.name.toLowerCase().contains(_filter.toLowerCase()))
        .toList();
    final common = info.sideEffects
        .where((e) => classifyFrequency(e.toMatch(info.matchedDrug)) == FrequencyClass.common)
        .length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${info.count} known side effects of ${info.matchedDrug} '
                '($common common). Source: SIDER 4.1',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              FrequencyChart(info: info),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search, e.g. nausea',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filter = v.trim()),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: shown.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final e = shown[i];
              return ListTile(
                dense: true,
                title: Text(e.name),
                trailing: _FrequencyChip(
                  label: e.frequency,
                  kind: classifyFrequency(e.toMatch(info.matchedDrug)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FrequencyChip extends StatelessWidget {
  const _FrequencyChip({required this.label, required this.kind});

  final String label;
  final FrequencyClass kind;

  @override
  Widget build(BuildContext context) {
    final color = switch (kind) {
      FrequencyClass.common => const Color(0xFF2E7D32),
      FrequencyClass.rare => const Color(0xFFEF6C00),
      FrequencyClass.unknown => const Color(0xFF757575),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 12)),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}


/// Week 6: how the side effects of a medicine split into common / rare /
/// frequency unknown (the same classes the alert rules use).
class FrequencyChart extends StatelessWidget {
  const FrequencyChart({super.key, required this.info});

  final DrugInfo info;

  @override
  Widget build(BuildContext context) {
    final counts = {for (final c in FrequencyClass.values) c: 0};
    for (final e in info.sideEffects) {
      final c = classifyFrequency(e.toMatch(info.matchedDrug));
      counts[c] = counts[c]! + 1;
    }
    const colors = {
      FrequencyClass.common: Color(0xFF2E7D32),
      FrequencyClass.rare: Color(0xFFEF6C00),
      FrequencyClass.unknown: Color(0xFF90A4AE),
    };
    const labels = {
      FrequencyClass.common: 'Common (1%+)',
      FrequencyClass.rare: 'Rare (< 1%)',
      FrequencyClass.unknown: 'Frequency unknown',
    };
    final total = info.sideEffects.length;
    if (total == 0) return const SizedBox.shrink();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            for (final c in FrequencyClass.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(
                        width: 130,
                        child: Text(labels[c]!, style: Theme.of(context).textTheme.bodySmall)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: counts[c]! / total,
                          minHeight: 12,
                          color: colors[c],
                          backgroundColor: colors[c]!.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                    SizedBox(
                        width: 44,
                        child: Text('${counts[c]}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
