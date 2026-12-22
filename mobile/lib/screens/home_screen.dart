import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../logic/alert_rules.dart';
import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../models/report.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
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
        text: 'Add what you take, with dose and time.',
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
        text: 'Tap how you feel and how strong it is.',
        status: recordedToday ? 'Recorded today' : 'Nothing recorded today',
        done: recordedToday,
        onTap: () => widget.onOpenTab(2),
      ),
      _Step(
        number: 3,
        icon: Icons.assignment_outlined,
        title: 'Side Effect Report',
        text: 'See which symptoms may be side effects.',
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
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 28),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    if (widget.user.isDemo) ...[const SizedBox(height: 16), _demoBanner(context)],
                    for (final (entry, flag) in _warnings.take(1)) ...[
                      const SizedBox(height: 16),
                      _warningCard(context, entry, flag),
                    ],
                    const SizedBox(height: 28),
                    Text('Get started in 3 steps', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    for (var i = 0; i < steps.length; i++)
                      _StepRow(
                        step: steps[i],
                        isNext: steps[i].number == next,
                        isLast: i == steps.length - 1,
                      ),
                    const SizedBox(height: 24),
                    Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        onTap: widget.onOpenFeedback,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            const IconTile(Icons.rate_review_outlined, size: 44),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('User Testing',
                                      style: Theme.of(context).textTheme.titleSmall),
                                  Text('Tried the app? Answer 5 short questions.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: AppColors.muted)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: AppColors.muted),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Not medical advice. In an emergency call 112.',
                      textAlign: TextAlign.center,
                      style:
                          Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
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
                    style:
                        Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 2),
                Text('Hello, ${widget.user.firstName}',
                    style: Theme.of(context).textTheme.headlineMedium),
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
              backgroundColor: AppColors.surface,
              child: Text(widget.user.initials,
                  style: const TextStyle(color: AppColors.pine, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      );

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
            child: Text('Demo Mode: you are trying the app with sample data.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.pine)),
          ),
          TextButton(onPressed: widget.onSignOut, child: const Text('Exit')),
        ]),
      );

  Widget _warningCard(BuildContext context, DiaryEntry entry, String flag) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.seriousSoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const IconTile(Icons.gpp_maybe_outlined,
                  size: 40, color: Colors.white, background: AppColors.serious),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Important safety warning',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: AppColors.serious, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 12),
            Text('You recorded "$flag" on ${friendlyDate(entry.start)}. '
                'Seek medical attention. If it is severe or sudden, call 112.'),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.serious),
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

/// One step on the vertical rail. The rail (circles joined by a line) shows
/// the order; the next step is the large dark card, the others stay small.
class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.isNext, required this.isLast});

  final _Step step;
  final bool isNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 36,
            child: Column(children: [
              const SizedBox(height: 18),
              _marker(),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: step.done ? AppColors.teal : AppColors.line,
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: isNext ? _NextCard(step: step) : _SmallCard(step: step),
            ),
          ),
        ],
      ),
    );
  }

  Widget _marker() {
    if (step.done && !isNext) {
      return Container(
        width: 30,
        height: 30,
        decoration: const BoxDecoration(color: AppColors.teal, shape: BoxShape.circle),
        child: const Icon(Icons.check, size: 18, color: Colors.white),
      );
    }
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isNext ? AppColors.pine : AppColors.surface,
        shape: BoxShape.circle,
        border: isNext ? null : Border.all(color: AppColors.line, width: 2),
      ),
      child: Text('${step.number}',
          style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: isNext ? Colors.white : AppColors.muted)),
    );
  }
}

/// The next step: dark, large, with a clear button.
class _NextCard extends StatelessWidget {
  const _NextCard({required this.step});

  final _Step step;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey('next-step'),
      color: AppColors.pine,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: step.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Next step',
                      style:
                          Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.mint)),
                ),
                Icon(step.icon, color: AppColors.mint, size: 28),
              ]),
              const SizedBox(height: 6),
              Text(step.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white)),
              const SizedBox(height: 4),
              Text(step.text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Colors.white.withValues(alpha: 0.78))),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.white, foregroundColor: AppColors.pine),
                  onPressed: step.onTap,
                  child: Text('Open ${step.title}'),
                ),
              ),
              const SizedBox(height: 10),
              Text(step.status,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.mint)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A step that is done or comes later: one compact white row.
class _SmallCard extends StatelessWidget {
  const _SmallCard({required this.step});

  final _Step step;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: step.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(children: [
            IconTile(step.icon, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(step.status,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: step.done ? AppColors.common : AppColors.muted,
                          fontWeight: step.done ? FontWeight.w500 : FontWeight.w400)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ]),
        ),
      ),
    );
  }
}
