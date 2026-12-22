import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../logic/alert_rules.dart';
import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../models/report.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import 'medicine_detail_screen.dart';

/// First tab: search a medicine and see its side effects (Student 1's
/// SIDER data). Also shows a safety warning when one was recorded, and the
/// user's next step (medicines -> diary -> report).
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.api,
    required this.user,
    required this.onOpenTab,
    required this.onAnalyze,
    required this.onSignOut,
  });

  final ApiClient api;
  final AppUser user;

  /// 1 = Medicines, 2 = Diary, 3 = Reports, 4 = More.
  final ValueChanged<int> onOpenTab;
  final ValueChanged<DiaryEntry> onAnalyze;
  final VoidCallback onSignOut;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _storage = const LocalStorage();
  final _searchCtrl = TextEditingController();

  List<Medicine> _medicines = [];
  List<DiaryEntry> _entries = [];
  List<String> _recent = [];
  bool _loading = true;

  static const _suggestions = ['Aspirin', 'Ibuprofen', 'Acetaminophen', 'Metformin'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final meds = await _storage.loadMedicines();
    final entries = await _storage.loadDiaryEntries()
      ..sort((a, b) => b.start.compareTo(a.start));
    final recent = await _storage.loadRecentSearches();
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _entries = entries;
      _recent = recent;
      _loading = false;
    });
  }

  /// Opens the side effects of [name] and remembers the search.
  Future<void> _search(String name) async {
    final query = name.trim();
    if (query.length < 2) return;
    final recent = [
      query,
      ..._recent.where((r) => r.toLowerCase() != query.toLowerCase()),
    ].take(8).toList();
    setState(() => _recent = recent);
    _storage.saveRecentSearches(recent);
    _searchCtrl.clear();
    FocusScope.of(context).unfocus();

    final saved = _medicines.where((m) => m.name.toLowerCase() == query.toLowerCase());
    final medicine = saved.isNotEmpty
        ? saved.first
        : Medicine(id: 'search', name: query, addedAt: DateTime.now());
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MedicineDetailScreen(medicine: medicine, api: widget.api),
    ));
  }

  void _clearRecent() {
    setState(() => _recent = []);
    _storage.saveRecentSearches([]);
  }

  /// Entries of the last 14 days with a symptom from the safety list.
  (DiaryEntry, String)? get _warning {
    final since = DateTime.now().subtract(const Duration(days: 14));
    for (final e in _entries.where((e) => e.start.isAfter(since))) {
      final candidates = [
        for (final t in e.symptoms) SymptomResult(text: presetLabel(t), term: t),
        if (e.text.isNotEmpty) SymptomResult(text: e.text),
      ];
      for (final s in candidates) {
        final flag = redFlagOf(s);
        if (flag != null) return (e, flag);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final text = Theme.of(context).textTheme;
    final warning = _warning;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'log',
        onPressed: () => widget.onOpenTab(2),
        icon: const Icon(Icons.edit_note),
        label: const Text('Log symptom'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 96),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    if (widget.user.isDemo) ...[const SizedBox(height: 16), _demoBanner(context)],
                    if (warning != null) ...[
                      const SizedBox(height: 16),
                      _warningCard(context, warning.$1, warning.$2),
                    ],
                    const SizedBox(height: 16),
                    _nextStepCard(context),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      textCapitalization: TextCapitalization.words,
                      onSubmitted: _search,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search, color: AppColors.teal),
                        hintText: 'Medicine name...',
                        suffixIcon: IconButton(
                          tooltip: 'Search',
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () => _search(_searchCtrl.text),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_recent.isNotEmpty) ...[
                      Row(children: [
                        Expanded(
                            child: Text('Recent searches',
                                style: text.bodyMedium?.copyWith(color: AppColors.muted))),
                        TextButton(onPressed: _clearRecent, child: const Text('Clear')),
                      ]),
                      for (final name in _recent) _row(name, Icons.north_west),
                    ] else ...[
                      Text('Try searching for',
                          style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                      const SizedBox(height: 8),
                      for (final name in _suggestions) _row(name, Icons.chevron_right),
                    ],
                    const SizedBox(height: 16),
                    Text('Side effects from the SIDER 4.1 drug database. Not medical advice.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text('Hello, ${widget.user.firstName}',
                    style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                const SizedBox(width: 6),
                const Icon(Icons.waving_hand, size: 16, color: Color(0xFFF5C04A)),
              ]),
              const SizedBox(height: 4),
              Text('What would you like to search?', style: text.headlineSmall),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          tooltip: 'Account',
          style: IconButton.styleFrom(backgroundColor: AppColors.tealSoft),
          onPressed: () => widget.onOpenTab(4),
          icon: const Icon(Icons.person, color: AppColors.teal),
        ),
      ],
    );
  }

  Widget _demoBanner(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        decoration: BoxDecoration(
          color: AppColors.tealSoft,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(children: [
          const Icon(Icons.science_outlined, color: AppColors.pine, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Demo Mode (sample data)',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.pine)),
          ),
          TextButton(onPressed: widget.onSignOut, child: const Text('Exit')),
        ]),
      );

  Widget _warningCard(BuildContext context, DiaryEntry entry, String flag) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.seriousSoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.serious.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const IconTile(Icons.gpp_maybe_outlined,
                size: 44, color: Colors.white, background: AppColors.seriousStrong),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Important safety warning',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(color: AppColors.serious)),
                  Text('"$flag" on ${friendlyDate(entry.start)}. Seek medical attention.',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.serious),
              onPressed: () => widget.onAnalyze(entry),
              child: const Text('View report'),
            ),
          ],
        ),
      );

  /// One card that says what to do next: add medicines, log a symptom,
  /// or read the report.
  Widget _nextStepCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final recordedToday = _entries.any((e) => isSameDay(e.start, DateTime.now()));
    final (IconData icon, String title, String detail, int tab) = _medicines.isEmpty
        ? (Icons.medication_outlined, 'Add your medicines', 'Step 1 of 3', 1)
        : !recordedToday
            ? (Icons.edit_note, "Log today's symptoms", 'Step 2 of 3', 2)
            : (Icons.assignment_outlined, 'Check your side effect report', 'Step 3 of 3', 3);
    return Material(
      key: const ValueKey('next-step'),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.teal.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: () => widget.onOpenTab(tab),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            IconTile(icon, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  Text('Next step  |  $detail',
                      style: text.bodySmall?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  minimumSize: const Size(64, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: const TextStyle(
                      fontFamily: 'Lexend', fontSize: 14, fontWeight: FontWeight.w600)),
              onPressed: () => widget.onOpenTab(tab),
              child: const Text('Open'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(String name, IconData trailing) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.control),
            onTap: () => _search(name),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                const Icon(Icons.medication_outlined, size: 20, color: AppColors.teal),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: Theme.of(context).textTheme.bodyLarge)),
                Icon(trailing, size: 18, color: AppColors.muted),
              ]),
            ),
          ),
        ),
      );
}
