import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../logic/usability_stats.dart';
import '../services/export/export.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';

/// WEEK 7 — Task-based usability test (about 10 real participants).
///
/// The observer keeps this screen open while the participant uses the app
/// on a second phone or browser tab. For each of the three tasks the
/// observer times it, notes the result, the difficulty (1-5) and where the
/// participant got stuck. Round 1 = before a UI fix, round 2 = after it, so
/// the report can compare them. Only real sessions are saved; the app never
/// creates example results.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _TaskForm {
  int seconds = 0;
  String? result;
  int? difficulty;
  final stuck = TextEditingController();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const _storage = LocalStorage();

  final _participantCtrl = TextEditingController();
  final _commentCtrl = TextEditingController();
  final _changeCtrl = TextEditingController();
  List<_TaskForm> _tasks = [for (final _ in usabilityTasks) _TaskForm()];
  int _round = 1;
  int? _overall;
  int? _running; // index of the task being timed
  Timer? _timer;

  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sessions = await _storage.loadUsabilitySessions();
    final note = await _storage.loadChangeNote();
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _changeCtrl.text = note;
      // After the first 5 participants, round 2 is the likely next one.
      _round = sessions.where((s) => s['round'] == 1).length >= 5 ? 2 : 1;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _participantCtrl.dispose();
    _commentCtrl.dispose();
    _changeCtrl.dispose();
    for (final t in _tasks) {
      t.stuck.dispose();
    }
    super.dispose();
  }

  void _startStop(int i) {
    _timer?.cancel();
    if (_running == i) {
      setState(() => _running = null);
      return;
    }
    setState(() {
      _running = i;
      _tasks[i].seconds = 0;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _tasks[i].seconds++);
    });
  }

  bool get _complete =>
      _running == null &&
      _overall != null &&
      _tasks.every((t) => t.seconds > 0 && t.result != null && t.difficulty != null);

  Future<void> _save() async {
    if (!_complete) return;
    final name = _participantCtrl.text.trim();
    _sessions.add({
      'id': newId(),
      'date': DateTime.now().toIso8601String(),
      'participant': name.isEmpty ? 'P${_sessions.length + 1}' : name,
      'round': _round,
      'tasks': [
        for (final t in _tasks)
          {
            'seconds': t.seconds,
            'result': t.result,
            'difficulty': t.difficulty,
            'stuck': t.stuck.text.trim(),
          },
      ],
      'overall': _overall,
      'comment': _commentCtrl.text.trim(),
    });
    await _storage.saveUsabilitySessions(_sessions);
    if (!mounted) return;
    for (final t in _tasks) {
      t.stuck.dispose();
    }
    setState(() {
      _tasks = [for (final _ in usabilityTasks) _TaskForm()];
      _overall = null;
      _participantCtrl.clear();
      _commentCtrl.clear();
      if (_sessions.where((s) => s['round'] == 1).length >= 5) _round = 2;
    });
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Session saved.')));
  }

  Future<void> _delete(Map<String, dynamic> s) async {
    setState(() => _sessions.remove(s));
    await _storage.saveUsabilitySessions(_sessions);
  }

  Future<void> _downloadCsv() async {
    final now = DateTime.now();
    final ok = await downloadText(
        'usability-test-${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}.csv',
        usabilityCsv(_sessions));
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('CSV copied to the clipboard.')));
    }
  }

  static String _time(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('User Testing')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text(
                  'For the observer. The participant uses the app on a second phone or browser '
                  'tab. Time each task and note what happened.',
                  style: text.bodyMedium?.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                _participant(context),
                for (var i = 0; i < usabilityTasks.length; i++) ...[
                  const SizedBox(height: 12),
                  _taskCard(context, i),
                ],
                const SizedBox(height: 12),
                _overallCard(context),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _complete ? _save : null,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save session'),
                ),
                if (!_complete)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        'Time every task, choose its result and difficulty, and rate the app.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(color: AppColors.muted)),
                  ),
                const SizedBox(height: 28),
                _results(context),
              ],
            ),
    );
  }

  Widget _participant(BuildContext context) => AppPanel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _participantCtrl,
              decoration: InputDecoration(
                  labelText: 'Participant code', hintText: 'P${_sessions.length + 1}'),
            ),
            const SizedBox(height: 14),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('Round 1')),
                ButtonSegment(value: 2, label: Text('Round 2')),
              ],
              selected: {_round},
              onSelectionChanged: (v) => setState(() => _round = v.first),
            ),
            const SizedBox(height: 6),
            Text('Round 1 = before the UI fix (first 5 people), round 2 = after it.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
          ],
        ),
      );

  Widget _taskCard(BuildContext context, int i) {
    final text = Theme.of(context).textTheme;
    final t = _tasks[i];
    final running = _running == i;
    return AppPanel(
      key: ValueKey('task-$i'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Task ${i + 1}', style: text.labelMedium?.copyWith(color: AppColors.teal)),
          Text(usabilityTasks[i], style: text.titleSmall),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(_time(t.seconds),
                  style: text.headlineSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: running ? AppColors.teal : AppColors.ink)),
            ),
            FilledButton.icon(
              style: running
                  ? FilledButton.styleFrom(
                      backgroundColor: AppColors.seriousStrong, foregroundColor: Colors.white)
                  : null,
              onPressed: _running != null && !running ? null : () => _startStop(i),
              icon: Icon(running ? Icons.stop : Icons.play_arrow),
              label: Text(running ? 'Stop' : (t.seconds > 0 ? 'Restart' : 'Start')),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in taskResults.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: t.result == e.key,
                onSelected: (_) => setState(() => t.result = e.key),
              ),
          ]),
          const SizedBox(height: 12),
          Text('Difficulty (1 very easy, 5 very hard)',
              style: text.bodySmall?.copyWith(color: AppColors.muted)),
          const SizedBox(height: 6),
          Row(children: [
            for (var d = 1; d <= 5; d++) ...[
              if (d > 1) const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  key: ValueKey('task-$i-difficulty-$d'),
                  showCheckmark: false,
                  label: SizedBox(
                      width: double.infinity, child: Text('$d', textAlign: TextAlign.center)),
                  selected: t.difficulty == d,
                  onSelected: (_) => setState(() => t.difficulty = d),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          TextField(
            controller: t.stuck,
            decoration: const InputDecoration(hintText: 'Where did they get stuck?'),
          ),
        ],
      ),
    );
  }

  Widget _overallCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('How easy was the app overall? (1 very hard, 5 very easy)', style: text.titleSmall),
          const SizedBox(height: 10),
          Row(children: [
            for (var d = 1; d <= 5; d++) ...[
              if (d > 1) const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  key: ValueKey('overall-$d'),
                  showCheckmark: false,
                  label: SizedBox(
                      width: double.infinity, child: Text('$d', textAlign: TextAlign.center)),
                  selected: _overall == d,
                  onSelected: (_) => setState(() => _overall = d),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          TextField(
            controller: _commentCtrl,
            decoration: const InputDecoration(hintText: 'Comment (optional)'),
          ),
        ],
      ),
    );
  }

  // ---------------- results ----------------

  Widget _results(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sessions = _sessions.where(isUsabilitySession).toList();
    final r1 = sessions.where((s) => s['round'] == 1).length;
    final r2 = sessions.where((s) => s['round'] == 2).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('Results', style: text.titleLarge)),
          if (sessions.isNotEmpty)
            TextButton.icon(
              onPressed: _downloadCsv,
              icon: const Icon(Icons.download),
              label: const Text('CSV'),
            ),
        ]),
        Text('${sessions.length} participants  |  Round 1: $r1  |  Round 2: $r2',
            key: const ValueKey('usability-count'),
            style: text.bodySmall?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 12),
        if (sessions.isEmpty)
          const AppPanel(
            padding: EdgeInsets.all(16),
            child: Text('No sessions yet. Results appear here after the first participant.'),
          )
        else ...[
          for (var i = 0; i < usabilityTasks.length; i++) ...[
            _taskChart(context, sessions, i),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          AppPanel(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _changeCtrl,
              minLines: 2,
              maxLines: 4,
              onChanged: _storage.saveChangeNote,
              decoration: const InputDecoration(
                labelText: 'What did you change after round 1?',
                hintText: 'e.g. The report button was small, so it was made bigger.',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Sessions', style: text.titleMedium),
          const SizedBox(height: 8),
          for (final s in sessions.reversed)
            Card(
              child: ListTile(
                title: Text('${s['participant']}  (round ${s['round']})'),
                subtitle: Text('${friendlyDate(DateTime.parse(s['date'] as String))}  |  '
                    'times ${[
                  for (final t in s['tasks'] as List) _time(t['seconds'] as int)
                ].join(', ')}'
                    '  |  overall ${s['overall']}/5'),
                trailing: IconButton(
                  tooltip: 'Delete session',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(s),
                ),
              ),
            ),
        ],
      ],
    );
  }

  /// Round 1 vs round 2 for one task: average time as bars, success rate and
  /// difficulty as numbers.
  Widget _taskChart(BuildContext context, List<Map<String, dynamic>> sessions, int i) {
    final text = Theme.of(context).textTheme;
    final rounds = [taskStats(sessions, 1, i), taskStats(sessions, 2, i)];
    final longest = rounds
        .whereType<TaskStats>()
        .map((s) => s.avgSeconds)
        .fold<double>(1, (a, b) => b > a ? b : a);
    final faster = speedUp(sessions, i);
    return AppPanel(
      key: ValueKey('chart-$i'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Task ${i + 1}: ${usabilityTasks[i]}', style: text.titleSmall),
          const SizedBox(height: 10),
          for (var r = 0; r < 2; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                SizedBox(
                    width: 62,
                    child: Text('Round ${r + 1}',
                        style: text.bodySmall?.copyWith(color: AppColors.muted))),
                Expanded(
                  child: rounds[r] == null
                      ? Text('no data', style: text.bodySmall?.copyWith(color: AppColors.muted))
                      : LayoutBuilder(
                          builder: (context, c) => Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              height: 14,
                              width: (c.maxWidth * rounds[r]!.avgSeconds / longest)
                                  .clamp(4, c.maxWidth),
                              decoration: BoxDecoration(
                                color: r == 0 ? AppColors.rare : AppColors.teal,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: rounds[r] == null
                      ? const SizedBox()
                      : Text(
                          '${rounds[r]!.avgSeconds.round()} s  '
                          '${(rounds[r]!.successRate * 100).round()}% ok  '
                          'D ${rounds[r]!.avgDifficulty.toStringAsFixed(1)}',
                          textAlign: TextAlign.right,
                          style: text.labelSmall),
                ),
              ]),
            ),
          if (faster != null)
            Text(
              faster >= 0
                  ? 'Round 2 was ${faster.round()}% faster.'
                  : 'Round 2 was ${(-faster).round()}% slower.',
              style: text.bodySmall?.copyWith(
                  color: faster >= 0 ? AppColors.teal : AppColors.rare,
                  fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}
