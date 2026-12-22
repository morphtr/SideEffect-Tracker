import 'package:material_ui/material_ui.dart';

import '../logic/health_report.dart';
import '../services/export/export.dart';
import '../services/local_storage.dart';
import '../widgets/report_widgets.dart';

/// WEEK 7 (prepared now) — Usability test with about 10 people.
/// For each participant: which tasks they finished, how easy it was (1-5)
/// and their feedback. Results are kept on the device and can be
/// downloaded as CSV for the report chapter "User Testing".
class TestingScreen extends StatefulWidget {
  const TestingScreen({super.key});

  /// The tasks every participant is asked to do.
  static const tasks = [
    'Sign in or create an account',
    'Add a medicine',
    'Log a symptom (body map + intensity)',
    'Analyze a note and read the alert',
    'Find the history and print the report',
  ];

  static const easeLabels = ['1 - Very hard', '2 - Hard', '3 - OK', '4 - Easy', '5 - Very easy'];

  @override
  State<TestingScreen> createState() => _TestingScreenState();
}

class _TestingScreenState extends State<TestingScreen> {
  final _storage = const LocalStorage();
  final _feedbackCtrl = TextEditingController();

  List<Map<String, dynamic>> _results = [];
  int _participant = 1;
  final _done = <int>{};
  int _ease = 5;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final results = await _storage.loadUsabilityTests();
    if (!mounted) return;
    setState(() {
      _results = results;
      _participant = _nextFree();
      _loading = false;
    });
  }

  int _nextFree() {
    final used = _results.map((r) => r['participant'] as int).toSet();
    for (var i = 1; i <= 10; i++) {
      if (!used.contains(i)) return i;
    }
    return 10;
  }

  Future<void> _save() async {
    _results.removeWhere((r) => r['participant'] == _participant); // re-test replaces
    _results.add({
      'participant': _participant,
      'tasks': [for (var i = 0; i < TestingScreen.tasks.length; i++) _done.contains(i)],
      'ease': _ease,
      'feedback': _feedbackCtrl.text.trim(),
      'date': DateTime.now().toIso8601String(),
    });
    _results.sort((a, b) => (a['participant'] as int).compareTo(b['participant'] as int));
    await _storage.saveUsabilityTests(_results);
    if (!mounted) return;
    setState(() {
      _done.clear();
      _ease = 5;
      _feedbackCtrl.clear();
      _participant = _nextFree();
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Test result saved')));
  }

  Future<void> _deleteResult(Map<String, dynamic> r) async {
    setState(() => _results.remove(r));
    await _storage.saveUsabilityTests(_results);
  }

  Future<void> _downloadCsv() async {
    String cell(String s) => s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
    final b = StringBuffer('participant,${List.generate(TestingScreen.tasks.length, (i) => 'task${i + 1}').join(',')},ease,feedback\n');
    for (final r in _results) {
      final tasks = (r['tasks'] as List).cast<bool>();
      b.writeln([
        '${r['participant']}',
        ...tasks.map((t) => t ? 'done' : 'not done'),
        '${r['ease']}',
        cell(r['feedback'] as String? ?? ''),
      ].join(','));
    }
    final saved = await downloadText('usability-test-${LocalDateKey.of(DateTime.now())}.csv', b.toString());
    if (!saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('CSV copied to the clipboard.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final n = _results.length;
    final avgEase = n == 0
        ? null
        : _results.map((r) => r['ease'] as int).reduce((a, b) => a + b) / n;
    final taskRate = List.generate(TestingScreen.tasks.length, (i) {
      if (n == 0) return 0.0;
      return _results.where((r) => (r['tasks'] as List)[i] == true).length / n;
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Usability Test')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('Ask about ten people to do these tasks with the app, then save their result.',
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Participant checklist', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    key: ValueKey('p$_participant'),
                    initialValue: _participant,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Participant number (1-10)'),
                    items: [
                      for (var i = 1; i <= 10; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(_results.any((r) => r['participant'] == i)
                              ? 'Participant $i (done, saving replaces it)'
                              : 'Participant $i'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _participant = v ?? 1),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < TestingScreen.tasks.length; i++)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(TestingScreen.tasks[i]),
                      value: _done.contains(i),
                      onChanged: (v) => setState(() => v == true ? _done.add(i) : _done.remove(i)),
                    ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: ValueKey('e$_ease'),
                    initialValue: _ease,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ease of use'),
                    items: [
                      for (var i = 5; i >= 1; i--)
                        DropdownMenuItem(value: i, child: Text(TestingScreen.easeLabels[i - 1])),
                    ],
                    onChanged: (v) => setState(() => _ease = v ?? 5),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _feedbackCtrl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                        labelText: 'Feedback (optional)', hintText: 'What can be improved?'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: const Text('Save test result'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text('Test results', style: Theme.of(context).textTheme.titleMedium)),
            if (n > 0)
              TextButton.icon(
                  onPressed: _downloadCsv,
                  icon: const Icon(Icons.download),
                  label: const Text('CSV')),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            StatBox(value: '$n/10', label: 'Participants'),
            const SizedBox(width: 8),
            StatBox(value: avgEase == null ? '–' : avgEase.toStringAsFixed(1), label: 'Avg. ease (1-5)'),
          ]),
          if (n > 0) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Task completion', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    for (var i = 0; i < TestingScreen.tasks.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${TestingScreen.tasks[i]}  ${(taskRate[i] * 100).round()}%',
                                style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 2),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(value: taskRate[i], minHeight: 8),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final r in _results)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(child: Text('${r['participant']}')),
                  title: Text('${(r['tasks'] as List).where((t) => t == true).length}/'
                      '${TestingScreen.tasks.length} tasks · ease ${r['ease']}/5'),
                  subtitle: (r['feedback'] as String? ?? '').isEmpty
                      ? null
                      : Text(r['feedback'] as String),
                  trailing: IconButton(
                    tooltip: 'Delete result',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteResult(r),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
