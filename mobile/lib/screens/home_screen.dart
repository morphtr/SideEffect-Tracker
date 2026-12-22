import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import '../widgets/body_map.dart';

/// WEEK 6 — Home screen: greeting with one "Log a symptom" button,
/// today's medicines ("Mark taken") and the recent symptoms.
/// On a wide screen the two cards are side by side.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.onOpenTab,
    required this.onAnalyze,
    required this.onSignOut,
  });

  final AppUser user;

  /// 1 = Medicines, 2 = Diary, 3 = Report.
  final ValueChanged<int> onOpenTab;
  final ValueChanged<DiaryEntry> onAnalyze;
  final VoidCallback onSignOut;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = const LocalStorage();
  List<Medicine> _medicines = [];
  List<DiaryEntry> _entries = [];
  Set<String> _taken = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final meds = await _storage.loadMedicines()
      ..sort((a, b) => (a.time ?? '99').compareTo(b.time ?? '99'));
    final entries = await _storage.loadDiaryEntries()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
      });
    final taken = await _storage.loadTaken(now);
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _entries = entries;
      _taken = taken;
      _loading = false;
    });
  }

  void _toggleTaken(Medicine m) {
    setState(() => _taken.contains(m.id) ? _taken.remove(m.id) : _taken.add(m.id));
    _storage.saveTaken(DateTime.now(), _taken);
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 760;
          Widget pair(Widget a, Widget b) => wide
              ? IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: a),
                    const SizedBox(width: 14),
                    Expanded(child: b),
                  ]),
                )
              : Column(children: [a, const SizedBox(height: 14), b]);

          return ListView(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.of(context).padding.top + (wide ? 24 : 12), 16, 24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _hero(context),
                      const SizedBox(height: 16),
                      pair(_medicinesCard(context), _symptomsCard(context)),
                      const SizedBox(height: 16),
                      Text(
                        'Educational prototype, not medical advice. In an emergency call 112.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 16, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B3D3A), Color(0xFF00796B)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(formatDate(DateTime.now()),
                        style: const TextStyle(color: Color(0xFF80CBC4), fontWeight: FontWeight.w600)),
                  ),
                  _accountMenu(),
                ],
              ),
              const SizedBox(height: 6),
              Text('$_greeting, ${widget.user.firstName}.',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'Write how you feel; the app checks it against your medicines.',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              Wrap(children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFA7F3D0),
                      foregroundColor: const Color(0xFF0B3D3A)),
                  onPressed: () => widget.onOpenTab(2),
                  icon: const Icon(Icons.add),
                  label: const Text('Log a symptom'),
                ),
              ]),
            ],
          ),
    );
  }

  Widget _accountMenu() => PopupMenuButton<String>(
        tooltip: 'Account',
        onSelected: (v) {
          if (v == 'out') widget.onSignOut();
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            enabled: false,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(widget.user.name),
              subtitle: Text(widget.user.email),
            ),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'out',
            child: ListTile(
                contentPadding: EdgeInsets.zero, leading: Icon(Icons.logout), title: Text('Sign out')),
          ),
        ],
        child: CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFA7F3D0),
          child: Text(widget.user.initials,
              style: const TextStyle(color: Color(0xFF0B3D3A), fontWeight: FontWeight.w800)),
        ),
      );

  Widget _cardTitle(BuildContext context, String title, String action, int tab) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          TextButton(onPressed: () => widget.onOpenTab(tab), child: Text(action)),
        ],
      );

  Widget _medicinesCard(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _cardTitle(context, "Today's medicines", 'View all', 1),
              if (_medicines.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No medicines yet. Add the medicines you take.'),
                )
              else
                for (final m in _medicines.take(4))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(Icons.medication, color: Theme.of(context).colorScheme.primary),
                    ),
                    title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${m.time ?? 'Any time'} · '
                        '${_taken.contains(m.id) ? 'Taken today' : 'Not yet recorded'}'),
                    trailing: _taken.contains(m.id)
                        ? FilledButton.tonalIcon(
                            onPressed: () => _toggleTaken(m),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Taken'))
                        : OutlinedButton(
                            onPressed: () => _toggleTaken(m), child: const Text('Mark taken')),
                  ),
            ],
          ),
        ),
      );

  Widget _symptomsCard(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _cardTitle(context, 'Recent symptoms', 'History', 3),
              if (_entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No notes yet. Log how you feel today.'),
                )
              else
                for (final e in _entries.take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(Icons.favorite_border, color: Theme.of(context).colorScheme.primary),
                    ),
                    title: Text(e.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text([friendlyDate(e.date), if (e.bodyArea != null) e.bodyArea!].join(' · ')),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (e.intensity != null) IntensityBadge(value: e.intensity!),
                      IconButton(
                        tooltip: 'Analyze',
                        icon: const Icon(Icons.auto_awesome),
                        onPressed: () => widget.onAnalyze(e),
                      ),
                    ]),
                  ),
            ],
          ),
        ),
      );
}
