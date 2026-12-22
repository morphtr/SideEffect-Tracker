import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import '../widgets/app_logo.dart';
import '../widgets/report_widgets.dart';

/// WEEK 6 — Home screen (dashboard): a summary of the user's medicines and
/// diary, today's note, and shortcuts to the other tabs.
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
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final meds = await _storage.loadMedicines();
    final entries = await _storage.loadDiaryEntries()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
      });
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _entries = entries;
      _loading = false;
    });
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
    final today = DateUtils.dateOnly(DateTime.now());
    final todayNotes = _entries.where((e) => DateUtils.isSameDay(e.date, today)).toList();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _header(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Row(
                      children: [
                        _StatCard(
                            icon: Icons.medication,
                            value: '${_medicines.length}',
                            label: 'Medicines',
                            color: const Color(0xFF00897B),
                            onTap: () => widget.onOpenTab(1)),
                        const SizedBox(width: 10),
                        _StatCard(
                            icon: Icons.edit_note,
                            value: '${_entries.length}',
                            label: 'Diary notes',
                            color: const Color(0xFF5C6BC0),
                            onTap: () => widget.onOpenTab(2)),
                        const SizedBox(width: 10),
                        _StatCard(
                            icon: Icons.local_fire_department,
                            value: '$_streak',
                            label: 'Day streak',
                            color: const Color(0xFFFF7043)),
                      ],
                    ),
                  ),
                  _todayCard(context, todayNotes),
                  const SizedBox(height: 20),
                  _sectionTitle(context, 'Quick actions'),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.3,
                    children: [
                      _ActionTile(
                          icon: Icons.add_circle_outline,
                          label: 'Add medicine',
                          onTap: () => widget.onOpenTab(1)),
                      _ActionTile(
                          icon: Icons.edit_outlined,
                          label: 'Write a note',
                          onTap: () => widget.onOpenTab(2)),
                      _ActionTile(
                          icon: Icons.assessment_outlined,
                          label: 'See report',
                          onTap: () => widget.onOpenTab(3)),
                      _ActionTile(
                          icon: Icons.rule,
                          label: 'Alert rules',
                          onTap: () => showAlertRulesDialog(context)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _sectionTitle(context, 'My medicines',
                      trailing: TextButton(
                          onPressed: () => widget.onOpenTab(1), child: const Text('See all'))),
                  if (_medicines.isEmpty)
                    const Text('No medicines yet. Add the medicines you take.')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in _medicines.take(6))
                          Chip(
                            avatar: const Icon(Icons.medication_outlined, size: 18),
                            label: Text(m.sideEffectCount == null
                                ? m.name
                                : '${m.name} · ${m.sideEffectCount} side effects'),
                          ),
                      ],
                    ),
                  if (_entries.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionTitle(context, 'Recent notes',
                        trailing: TextButton(
                            onPressed: () => widget.onOpenTab(2), child: const Text('See all'))),
                    for (final e in _entries.take(3))
                      Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: const Icon(Icons.sticky_note_2_outlined),
                          title: Text(e.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(friendlyDate(e.date)),
                          trailing: IconButton(
                            tooltip: 'Analyze',
                            icon: const Icon(Icons.auto_awesome),
                            onPressed: () => widget.onAnalyze(e),
                          ),
                        ),
                      ),
                  ],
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
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 12, 48),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF004D40), Color(0xFF00897B)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Row(
        children: [
          const AppLogo(size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$_greeting,', style: const TextStyle(color: Colors.white70)),
                Text(widget.user.firstName,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
                Text(formatDate(DateTime.now()),
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
          PopupMenuButton<String>(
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
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.logout),
                    title: Text('Sign out')),
              ),
            ],
            child: CircleAvatar(
              radius: 22,
              backgroundColor: Colors.white,
              child: Text(widget.user.initials,
                  style: const TextStyle(color: Color(0xFF00695C), fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayCard(BuildContext context, List<DiaryEntry> todayNotes) {
    final scheme = Theme.of(context).colorScheme;
    final written = todayNotes.isNotEmpty;
    return Card(
      color: written ? scheme.primaryContainer : const Color(0xFFFFF3E0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(written ? Icons.check_circle : Icons.edit_calendar,
                size: 36, color: written ? scheme.primary : const Color(0xFFEF6C00)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(written ? "Today's note is written" : 'How do you feel today?',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    written
                        ? todayNotes.first.text
                        : 'Write a short note; the app checks it for side effects.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            written
                ? FilledButton.tonal(
                    onPressed: () => widget.onAnalyze(todayNotes.first),
                    child: const Text('Analyze'))
                : FilledButton(
                    onPressed: () => widget.onOpenTab(2), child: const Text('Write')),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text, {Widget? trailing}) => Row(
        children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          if (trailing != null) trailing,
        ],
      );

  Widget _disclaimer(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.health_and_safety_outlined),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                    'Educational prototype, not medical advice. In an emergency call 112.'),
              ),
            ],
          ),
        ),
      );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        elevation: 3,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(height: 6),
                Text(value,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                Text(label,
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }
}
