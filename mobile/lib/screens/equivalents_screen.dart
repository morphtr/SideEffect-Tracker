import 'package:material_ui/material_ui.dart';

import '../data/turkish_names.dart';
import '../models/drug_safety.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';

/// WEEK 6: brands sold in Turkey with the same active ingredient
/// (GET /drugs/{name}/equivalents). Brands that only share one ingredient are
/// in a separate list, because they are not substitutes.
class EquivalentsScreen extends StatefulWidget {
  const EquivalentsScreen({super.key, required this.name, required this.api});

  final String name;
  final ApiClient api;

  @override
  State<EquivalentsScreen> createState() => _EquivalentsScreenState();
}

class _EquivalentsScreenState extends State<EquivalentsScreen> {
  late Future<Equivalents?> _future = widget.api.getEquivalents(widget.name);

  void _retry() => setState(() {
        _future = widget.api.getEquivalents(widget.name);
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Other brands')),
        body: FutureBuilder<Equivalents?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: snapshot.hasError
                  ? [
                      EmptyStateCard(
                        icon: Icons.cloud_off_outlined,
                        title: 'Could not load brands',
                        text: '${snapshot.error}',
                        action: OutlinedButton(onPressed: _retry, child: const Text('Try again')),
                      ),
                    ]
                  : _content(context, snapshot.data),
            );
          },
        ),
      );

  List<Widget> _content(BuildContext context, Equivalents? e) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.muted);
    if (e == null || (e.exact.isEmpty && e.shared.isEmpty)) {
      return [
        EmptyStateCard(
          icon: Icons.search_off,
          title: 'No other brands found',
          text: 'Our list of brands in Turkey is short and has no other brand for '
              '"${widget.name}". Your pharmacist can tell you more.',
        ),
      ];
    }
    return [
      Text(widget.name, style: text.titleLarge),
      Text('Active ingredient${e.ingredients.length == 1 ? '' : 's'}: ${e.ingredients.join(', ')}',
          style: muted),
      Text('In Turkish: ${e.ingredients.map((i) => turkishName(i) ?? i).join(', ')}', style: muted),
      const SizedBox(height: 16),
      AppPanel(
        color: AppColors.rareSoft,
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, size: 20, color: AppColors.rare),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                'Do not change brands on your own. The dose can be different: ask your '
                'pharmacist or doctor. Never take two of these together.',
                style: text.bodySmall),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      Text('Same active ingredient${e.ingredients.length == 1 ? '' : 's'}',
          style: text.titleMedium),
      const SizedBox(height: 10),
      if (e.exact.isEmpty)
        Text('No brand in our list has exactly the same ingredients.', style: muted)
      else
        for (final b in e.exact) _brand(context, b, same: true),
      if (e.shared.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('Not the same medicine', style: text.titleMedium),
        const SizedBox(height: 4),
        Text(
            'These share an ingredient, but their contents are different. They are not substitutes.',
            style: muted),
        const SizedBox(height: 10),
        for (final b in e.shared) _brand(context, b, same: false),
      ],
    ];
  }

  Widget _brand(BuildContext context, BrandInfo b, {required bool same}) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppPanel(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          IconTile(same ? Icons.medication : Icons.call_split,
              size: 40,
              color: same ? AppColors.teal : AppColors.rare,
              background: same ? AppColors.tealSoft : AppColors.rareSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.brand, style: text.titleSmall),
              Text(b.ingredients.join(' + '),
                  style: text.bodySmall?.copyWith(color: AppColors.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
