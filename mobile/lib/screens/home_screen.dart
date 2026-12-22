import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import '../widgets/body_map.dart';
import '../widgets/report_widgets.dart';

/// WEEK 6 — Home screen (dashboard): greeting, daily mood check-in,
/// today's medicines ("Mark taken"), recent symptoms and shortcuts.
/// On a wide screen the cards are shown in two columns.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.onOpenTab,
    required this.onAnalyze,
    required this.onSignOut,
  });

  final AppUser user;

  /// 1 = Medicines, 2 = Log (diary), 3 = Report, 4 = Testing.
  final ValueChanged<int> onOpenTab;
  final ValueChanged<DiaryEntry> onAnalyze;
  final VoidCallback onSignOut;

  /// Daily check-in: face icon + word + colour (index 0 = best).
  /// (Icons, not emoji: the offline demo has no emoji font.)
  static const moods = [
    (Icons.sentiment_very_satisfied, 'Great', Color(0xFF2E7D32)),
    (Icons.sentiment_satisfied, 'Good', Color(0xFF7CB342)),
    (Icons.sentiment_neutral, 'Okay', Color(0xFFF9A825)),
    (Icons.sentiment_dissatisfied, 'Low', Color(0xFFEF6C00)),
    (Icons.sick_outlined, 'Unwell', Color(0xFFC62828)),
  ];

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = const LocalStorage();
  List<Medicine> _medicines = [];
  List<DiaryEntry> _entries = [];
  Set<String> _taken = {};
  int? _mood;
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
    final mood = await _storage.loadMood(now);
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _entries = entries;
      _taken = taken;
      _mood = mood;
      _loading = false;
    });
  }

  void _setMood(int mood) {
    setState(() => _mood = mood);
    _storage.saveMood(DateTime.now(), mood);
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

  /// Days in a row (ending today or yesterday) with at least one note.
  int get _streak {
    final days = _entries.map((e) => DateUtils.dateOnly(e.date)).toSet();
    var day = DateUtils.dateOnly(DateTime.now());
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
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
                      _hero(context, wide),
                      const SizedBox(height: 14),
                      pair(_moodCard(context), _overviewCard(context)),
                      const SizedBox(height: 20),
                      Text('Quick actions', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      GridView.count(
                        crossAxisCount: wide ? 4 : 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: wide ? 2.6 : 2.3,
                        children: [
                          _ActionTile(
                              icon: Icons.accessibility_new,
                              label: 'Log a symptom',
                              onTap: () => widget.onOpenTab(2)),
                          _ActionTile(
                              icon: Icons.add_circle_outline,
                              label: 'Add medicine',
                              onTap: () => widget.onOpenTab(1)),
                          _ActionTile(
                              icon: Icons.assessment_outlined,
                              label: 'Health report',
                              onTap: () => widget.onOpenTab(3)),
                          _ActionTile(
                              icon: Icons.fact_check_outlined,
                              label: 'Test the app',
                              onTap: () => widget.onOpenTab(4)),
                        ],
                      ),
                      const SizedBox(height: 20),
                      pair(_medicinesCard(context), _symptomsCard(context)),
                      const SizedBox(height: 20),
                      _disclaimer(context),
                      const SizedBox(height: 12),
                      Text(
                        'Team: Onur Ak (backend) · Recep Eren Özeren (AI) · Mustafa Koçum (mobile)',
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

  Widget _hero(BuildContext context, bool wide) {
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
      child: Stack(
        children: [
          if (wide)
            Positioned(
              right: 20,
              top: 0,
              bottom: 0,
              child: Container(
                width: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: const Icon(Icons.monitor_heart_outlined, size: 64, color: Color(0xFF80CBC4)),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('YOUR DAILY HEALTH JOURNAL · ${formatDate(DateTime.now()).toUpperCase()}',
                        style: const TextStyle(
                            color: Color(0xFF80CBC4),
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700)),
                  ),
                  _accountMenu(),
                ],
              ),
              const SizedBox(height: 6),
              Text('$_greeting, ${widget.user.firstName}.',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Padding(
                padding: EdgeInsets.only(right: wide ? 180 : 0),
                child: const Text(
                  'Keep track of your medicines and how you feel, one day at a time. '
                  'The app checks your notes for known side effects.',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 10, runSpacing: 8, children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFA7F3D0),
                      foregroundColor: const Color(0xFF0B3D3A)),
                  onPressed: () => widget.onOpenTab(2),
                  icon: const Icon(Icons.add),
                  label: const Text('Log a symptom'),
                ),
                if (_entries.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54)),
                    onPressed: () => widget.onAnalyze(_entries.first),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Analyze latest note'),
                  ),
              ]),
            ],
          ),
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

  Widget _moodCard(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How do you feel today?', style: Theme.of(context).textTheme.titleMedium),
              Text(_mood == null ? 'Choose your daily check-in.' : 'Saved for today. Tap to change.',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < HomeScreen.moods.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: _moodButton(context, i)),
                  ],
                ],
              ),
            ],
          ),
        ),
      );

  Widget _moodButton(BuildContext context, int i) {
    final (icon, word, color) = HomeScreen.moods[i];
    final selected = _mood == i;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? scheme.primary : Colors.transparent, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _setMood(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(children: [
            Icon(icon, size: 28, color: color),
            const SizedBox(height: 2),
            Text(word, style: Theme.of(context).textTheme.bodySmall, maxLines: 1),
          ]),
        ),
      ),
    );
  }

  Widget _overviewCard(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your overview', style: Theme.of(context).textTheme.titleMedium),
              Text('Your latest recorded information', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              Row(children: [
                StatBox(value: '${_medicines.length}', label: 'Medicines'),
                const SizedBox(width: 8),
                StatBox(value: '${_entries.length}', label: 'Notes'),
                const SizedBox(width: 8),
                StatBox(value: '$_streak', label: 'Day streak'),
              ]),
            ],
          ),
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

  Widget _disclaimer(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.health_and_safety_outlined),
              SizedBox(width: 12),
              Expanded(
                child: Text('Educational prototype, not medical advice. In an emergency call 112.'),
              ),
            ],
          ),
        ),
      );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFDCE8E6)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: scheme.primaryContainer, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: scheme.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }
}
