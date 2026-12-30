/// Week 7 task-based usability test: the three tasks and the numbers for
/// the report (average time, success rate, average difficulty per round).
///
/// A session (one participant) is saved as:
/// {"id", "date", "participant", "round": 1 | 2,
///  "tasks": [{"seconds": 42, "result": "done" | "help" | "failed",
///             "difficulty": 1-5, "stuck": "..."}, ...],
///  "overall": 1-5, "comment": "..."}
const usabilityTasks = [
  'Add a new medicine',
  'Write "I feel dizzy" in the Daily Diary',
  'Open the side effect report',
];

const taskResults = {'done': 'Done alone', 'help': 'Needed help', 'failed': 'Failed'};

class TaskStats {
  const TaskStats({
    required this.count,
    required this.avgSeconds,
    required this.successRate,
    required this.avgDifficulty,
  });

  final int count; // participants
  final double avgSeconds;
  final double successRate; // 0-1, "done alone" only
  final double avgDifficulty; // 1 = very easy, 5 = very hard
}

bool isUsabilitySession(Map<String, dynamic> s) => s['tasks'] is List && s['round'] is int;

/// Stats of task [task] (0-2) in [round] (1 or 2), or null if no data.
TaskStats? taskStats(List<Map<String, dynamic>> sessions, int round, int task) {
  final rows = [
    for (final s in sessions.where(isUsabilitySession))
      if (s['round'] == round && (s['tasks'] as List).length > task)
        (s['tasks'] as List)[task] as Map<String, dynamic>,
  ];
  if (rows.isEmpty) return null;
  double avg(Iterable<num> v) => v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
  return TaskStats(
    count: rows.length,
    avgSeconds: avg(rows.map((r) => r['seconds'] as num)),
    successRate: rows.where((r) => r['result'] == 'done').length / rows.length,
    avgDifficulty: avg(rows.map((r) => r['difficulty'] as num)),
  );
}

/// How much faster round 2 was than round 1 for a task, in percent
/// (negative = slower), or null if a round has no data.
double? speedUp(List<Map<String, dynamic>> sessions, int task) {
  final a = taskStats(sessions, 1, task);
  final b = taskStats(sessions, 2, task);
  if (a == null || b == null || a.avgSeconds == 0) return null;
  return (a.avgSeconds - b.avgSeconds) / a.avgSeconds * 100;
}

String _cell(String s) => s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;

/// One row per participant, for the usability test report.
String usabilityCsv(List<Map<String, dynamic>> sessions) {
  final head = [
    'date',
    'participant',
    'round',
    for (var i = 1; i <= usabilityTasks.length; i++) ...[
      'task${i}_seconds',
      'task${i}_result',
      'task${i}_difficulty_1_5',
      'task${i}_stuck',
    ],
    'overall_1_5',
    'comment',
  ];
  final b = StringBuffer('${head.join(',')}\n');
  for (final s in sessions.where(isUsabilitySession)) {
    final tasks = (s['tasks'] as List).cast<Map<String, dynamic>>();
    b.writeln([
      (s['date'] as String).substring(0, 16).replaceFirst('T', ' '),
      _cell(s['participant'] as String),
      '${s['round']}',
      for (final t in tasks) ...[
        '${t['seconds']}',
        '${t['result']}',
        '${t['difficulty']}',
        _cell(t['stuck'] as String? ?? ''),
      ],
      '${s['overall']}',
      _cell(s['comment'] as String? ?? ''),
    ].join(','));
  }
  return b.toString();
}
