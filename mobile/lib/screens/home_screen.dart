import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../logic/alert_rules.dart';
import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../models/report.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';

/// WEEK 6 — Home screen. Shows the three main tasks as big cards, in the
/// order they should be done (1 medicines, 2 diary, 3 report), and any
/// important safety warning at the top.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.onOpenTab,
    required this.onAnalyze,
    required this.onOpenFeedback,
    required this.onSignOut,
  });

  final AppUser user;

  /// 1 = Medicines, 2 = Diary, 3 = Reports.
  final ValueChanged<int> onOpenTab;
  final ValueChanged<DiaryEntry> onAnalyze;
  final VoidCallback onOpenFeedback;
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
      ..sort((a, b) => b.start.compareTo(a.start));
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _entries = entries;
      _loading = false;
    });
  }

  /// Entries of the last 14 days with a symptom from the safety list.
  /// (Checked on the phone with the alert rules; no server needed.)
  List<(DiaryEntry, String)> get _warnings {
    final since = DateTime.now().subtract(const Duration(days: 14));
    final result = <(DiaryEntry, String)>[];
    for (final e in _entries.where((e) => e.start.isAfter(since))) {
      final candidates = [
        for (final t in e.symptoms) SymptomResult(text: presetLabel(t), term: t),
        if (e.text.isNotEmpty) SymptomResult(text: e.text),
      ];
      for (final s in candidates) {
        final flag = redFlagOf(s);
        if (flag != null) {
          result.add((e, flag));
          break;
        }
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final today = DateTime.now();
    final recordedToday = _entries.any((e) => isSameDay(e.start, today));
    final steps = [
      _Step(
        number: 1,
        icon: Icons.medication_outlined,
        title: 'My Medicines',
        text: 'Add the medicines you take.',
        status: _medicines.isEmpty
            ? 'No medicines added yet'
            : '${_medicines.length} medicine${_medicines.length == 1 ? '' : 's'} added',
        done: _medicines.isNotEmpty,
        onTap: () => widget.onOpenTab(1),
      ),
      _Step(
        number: 2,
        icon: Icons.edit_note,
        title: 'Symptom Diary',
        text: "Record today's symptoms.",
        status: recordedToday ? 'Recorded today' : 'Nothing recorded today',
        done: recordedToday,
        onTap: () => widget.onOpenTab(2),
      ),
      _Step(
        number: 3,
        icon: Icons.assignment_outlined,
        title: 'Side Effect Report',
        text: 'Review possible side effects and warnings.',
        status: _entries.isEmpty
            ? 'Record a symptom first'
            : '${_entries.length} entr${_entries.length == 1 ? 'y' : 'ies'} to review',
        done: false,
        onTap: () => widget.onOpenTab(3),
      ),
    ];
    // The first step that is not done yet is the "next step".
    final next = _medicines.isEmpty ? 1 : (!recordedToday ? 2 : 3);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 16, 16, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    if (widget.user.isDemo) ...[const SizedBox(height: 12), _demoBanner(context)],
                    for (final (entry, flag) in _warnings.take(1)) ...[
                      const SizedBox(height: 12),
                      _warningCard(context, entry, flag),
                    ],
                    const SizedBox(height: 20),
                    const Text('Get started in 3 steps',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('Follow the steps in order. The highlighted card is your next step.',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    for (final s in steps) ...[
                      _StepCard(step: s, isNext: s.number == next),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 4),
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                        leading: const Icon(Icons.rate_review_outlined),
                        title: const Text('User Testing',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text('Tried the app? Answer 5 short questions.'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: widget.onOpenFeedback,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'This app does not give medical advice. In an emergency call 112.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatDate(DateTime.now()),
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
                Text('Hello, ${widget.user.firstName}',
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Account',
            onSelected: (v) {
              if (v == 'out') widget.onSignOut();
              if (v == 'test') widget.onOpenFeedback();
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
                value: 'test',
                child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.rate_review_outlined),
                    title: Text('User Testing')),
              ),
              PopupMenuItem(
                value: 'out',
                child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.logout),
                    title: Text(widget.user.isDemo ? 'Exit Demo Mode' : 'Sign out')),
              ),
            ],
            child: CircleAvatar(
              radius: 24,
              backgroundColor: const Color(0xFF0F4C45),
              child: Text(widget.user.initials,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      );

  Widget _demoBanner(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: const Color(0xFFE0F4F2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          const Icon(Icons.science_outlined, color: Color(0xFF0F4C45)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Demo Mode: you are trying the app with sample data.')),
          TextButton(onPressed: widget.onSignOut, child: const Text('Exit')),
        ]),
      );

  Widget _warningCard(BuildContext context, DiaryEntry entry, String flag) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFDECEC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF2B8B5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.gpp_maybe_outlined, color: Color(0xFFB3261E)),
              SizedBox(width: 8),
              Text('Important safety warning',
                  style: TextStyle(
                      color: Color(0xFFB3261E), fontWeight: FontWeight.w800, fontSize: 16)),
            ]),
            const SizedBox(height: 6),
            Text('You recorded "$flag" (${friendlyDate(entry.start)}). This can be a warning '
                'sign: seek medical attention. If it is severe or sudden, call 112.'),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
              onPressed: () => widget.onAnalyze(entry),
              child: const Text('View report'),
            ),
          ],
        ),
      );
}

class _Step {
  final int number;
  final IconData icon;
  final String title;
  final String text;
  final String status;
  final bool done;
  final VoidCallback onTap;

  const _Step({
    required this.number,
    required this.icon,
    required this.title,
    required this.text,
    required this.status,
    required this.done,
    required this.onTap,
  });
}

/// One big step card: number, icon, title, what to do, and its status.
class _StepCard extends StatelessWidget {
  const _StepCard({required this.step, required this.isNext});

  final _Step step;
  final bool isNext;

  static const _dark = Color(0xFF0F4C45);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: isNext ? _dark : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isNext ? _dark : const Color(0xFFDCE8E6)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: step.onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isNext ? const Color(0xFF2EC4B6) : scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(step.icon, size: 30, color: isNext ? Colors.white : scheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isNext ? 'STEP ${step.number} · NEXT STEP' : 'STEP ${step.number}',
                        style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w700,
                            color: isNext ? const Color(0xFF9FE7DF) : scheme.primary)),
                    Text(step.title,
                        style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: isNext ? Colors.white : null)),
                    Text(step.text,
                        style: TextStyle(color: isNext ? Colors.white70 : null, fontSize: 15)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Icon(step.done ? Icons.check_circle : Icons.radio_button_unchecked,
                          size: 16,
                          color: isNext
                              ? const Color(0xFF9FE7DF)
                              : (step.done ? const Color(0xFF1B7A3D) : scheme.outline)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(step.status,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isNext ? const Color(0xFF9FE7DF) : null)),
                      ),
                    ]),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: isNext ? Colors.white : scheme.outline, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}
