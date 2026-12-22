import 'package:material_ui/material_ui.dart';

import '../services/export/export.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';

/// WEEK 7 — User Testing: about 10 real participants try the app and answer
/// these questions. Only real answers are saved (on this device); the app
/// never creates example results. They can be downloaded as CSV for the
/// report.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  static const questions = [
    'Was it easy to add a medicine?',
    'Was it easy to record a symptom?',
    'Was the side-effect report understandable?',
    'Were the warning messages clear?',
  ];
  static const answers = ['Yes', 'Partly', 'No'];
  static const ratingQuestion = 'How would you rate the application from 1 to 5?';

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _storage = const LocalStorage();
  final _participantCtrl = TextEditingController();
  final _commentCtrl = TextEditingController();

  List<Map<String, dynamic>> _saved = [];
  final _answers = <int, String>{};
  int? _rating;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _storage.loadFeedback().then((list) {
      if (!mounted) return;
      setState(() {
        _saved = list;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _participantCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  bool get _complete =>
      _answers.length == FeedbackScreen.questions.length && _rating != null;

  Future<void> _submit() async {
    if (!_complete) return;
    final participant = _participantCtrl.text.trim();
    _saved.add({
      'id': newId(),
      'date': DateTime.now().toIso8601String(),
      'participant': participant.isEmpty ? 'Participant ${_saved.length + 1}' : participant,
      'answers': [for (var i = 0; i < FeedbackScreen.questions.length; i++) _answers[i]],
      'rating': _rating,
      'comment': _commentCtrl.text.trim(),
    });
    await _storage.saveFeedback(_saved);
    if (!mounted) return;
    setState(() {
      _answers.clear();
      _rating = null;
      _participantCtrl.clear();
      _commentCtrl.clear();
    });
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Thank you! Your answers were saved.')));
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    setState(() => _saved.remove(r));
    await _storage.saveFeedback(_saved);
  }

  Future<void> _downloadCsv() async {
    String cell(String s) => s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
    final b = StringBuffer(
        'date,participant,${FeedbackScreen.questions.map(cell).join(',')},rating_1_to_5,comment\n');
    for (final r in _saved) {
      b.writeln([
        (r['date'] as String).substring(0, 16).replaceFirst('T', ' '),
        cell(r['participant'] as String),
        ...(r['answers'] as List).map((a) => '$a'),
        '${r['rating']}',
        cell(r['comment'] as String? ?? ''),
      ].join(','));
    }
    final now = DateTime.now();
    final saved = await downloadText(
        'user-testing-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.csv',
        b.toString());
    if (!saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('CSV copied to the clipboard.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('User Testing')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                const Text(
                  'After trying the app, please answer these questions. '
                  'Your honest answers help us improve it.',
                ),
                const SizedBox(height: 12),
                _form(context),
                const SizedBox(height: 24),
                _results(context),
              ],
            ),
    );
  }

  Widget _form(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _participantCtrl,
              decoration: const InputDecoration(
                labelText: 'Participant name or number (optional)',
              ),
            ),
            for (var i = 0; i < FeedbackScreen.questions.length; i++) ...[
              const SizedBox(height: 18),
              Text('${i + 1}. ${FeedbackScreen.questions[i]}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                emptySelectionAllowed: true,
                showSelectedIcon: false,
                segments: [
                  for (final a in FeedbackScreen.answers)
                    ButtonSegment(value: a, label: Text(a)),
                ],
                selected: {if (_answers[i] != null) _answers[i]!},
                onSelectionChanged: (s) => setState(() {
                  if (s.isEmpty) {
                    _answers.remove(i);
                  } else {
                    _answers[i] = s.first;
                  }
                }),
              ),
            ],
            const SizedBox(height: 18),
            const Text('5. ${FeedbackScreen.ratingQuestion}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star of 5',
                    iconSize: 36,
                    icon: Icon(
                      (_rating ?? 0) >= star ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: const Color(0xFFF2A900),
                    ),
                    onPressed: () => setState(() => _rating = star),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _commentCtrl,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Comments (optional)'),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _complete ? _submit : null,
              icon: const Icon(Icons.send),
              label: const Text('Submit answers'),
            ),
            if (!_complete)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Please answer all 5 questions.',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final n = _saved.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text('Results ($n of about 10 participants)',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          if (n > 0)
            TextButton.icon(
                onPressed: _downloadCsv,
                icon: const Icon(Icons.download),
                label: const Text('CSV')),
        ]),
        const SizedBox(height: 6),
        if (n == 0)
          const Text('No answers yet. Results appear here after the first participant '
              'submits the form.')
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Average rating: ${(_saved.map((r) => r['rating'] as int).reduce((a, b) => a + b) / n).toStringAsFixed(1)} / 5',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < FeedbackScreen.questions.length; i++) ...[
                    Text(FeedbackScreen.questions[i]),
                    const SizedBox(height: 4),
                    _answerBar(i, n),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
          for (final r in _saved.reversed)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                title: Text('${r['participant']} · ${r['rating']}/5'),
                subtitle: Text([
                  formatDate(DateTime.parse(r['date'] as String)),
                  (r['answers'] as List).join(' / '),
                  if ((r['comment'] as String? ?? '').isNotEmpty) '"${r['comment']}"',
                ].join('\n')),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Delete answer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(r),
                ),
              ),
            ),
        ],
      ],
    );
  }

  /// "Yes 7 · Partly 2 · No 1" as a coloured bar.
  Widget _answerBar(int question, int n) {
    final counts = {for (final a in FeedbackScreen.answers) a: 0};
    for (final r in _saved) {
      final a = (r['answers'] as List)[question] as String;
      counts[a] = (counts[a] ?? 0) + 1;
    }
    const colors = {'Yes': Color(0xFF1B7A3D), 'Partly': Color(0xFFE0A100), 'No': Color(0xFFB3261E)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              for (final a in FeedbackScreen.answers)
                if (counts[a]! > 0) Expanded(flex: counts[a]!, child: Container(color: colors[a])),
            ]),
          ),
        ),
        const SizedBox(height: 2),
        Text(FeedbackScreen.answers.map((a) => '$a ${counts[a]}').join(' · '),
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
