import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../utils/date_format.dart';
import 'note_analyzer.dart';

/// Report history: how often a symptom was recorded, and how long after the
/// linked medicine was started. Only uses the user's own diary entries.

/// The SIDER terms of an entry: the buttons, plus what the offline word
/// list finds in the note.
Set<String> termsOf(DiaryEntry e) => {
      ...e.symptoms,
      for (final f in findSymptomsOffline(e.text))
        if (f.term != null) f.term!,
    };

class SymptomHistory {
  const SymptomHistory({
    required this.term,
    required this.count,
    required this.first,
    this.medicine,
    this.daysAfterStart,
  });

  final String term;
  final int count; // entries with this symptom
  final DateTime first; // first time it was recorded
  final String? medicine; // medicine linked to the current entry
  final int? daysAfterStart; // first time - medicine start date (days)

  /// "Reported 2 times since Sat, 20 Dec. First time 3 days after starting Ibuprofen."
  String get sentence {
    final times = count == 1 ? 'Reported once' : 'Reported $count times';
    final when = friendlyDate(first);
    final relative = when == 'Today' || when == 'Yesterday';
    final since = count == 1
        ? (relative ? ', ${when.toLowerCase()}.' : ', on $when.')
        : when == 'Today'
            ? ' today.' // "Reported 2 times today.", not "since today"
            : (relative ? ' since ${when.toLowerCase()}.' : ' since $when.');
    final d = daysAfterStart;
    final after = (medicine == null || d == null)
        ? ''
        : d < 0
            ? ' First time before starting $medicine.'
            : d == 0
                ? ' First time on the day $medicine was started.'
                : ' First time ${d == 1 ? '1 day' : '$d days'} after starting $medicine.';
    return '$times$since$after';
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// History of each of [terms] (the symptoms of [current]) in [entries].
List<SymptomHistory> symptomHistory({
  required DiaryEntry current,
  required Iterable<String> terms,
  required List<DiaryEntry> entries,
  required List<Medicine> medicines,
}) {
  Medicine? linked;
  for (final m in medicines) {
    if (current.medicine != null && m.name.toLowerCase() == current.medicine!.toLowerCase()) {
      linked = m;
    }
  }
  final withTerms = [for (final e in entries) (e, termsOf(e))];
  final result = <SymptomHistory>[];
  for (final term in terms) {
    final dates = [
      for (final (e, t) in withTerms)
        if (t.contains(term)) e.start,
    ]..sort();
    if (dates.isEmpty) continue;
    final start = linked?.startDate;
    result.add(SymptomHistory(
      term: term,
      count: dates.length,
      first: dates.first,
      medicine: linked?.name,
      daysAfterStart: start == null ? null : _day(dates.first).difference(_day(start)).inDays,
    ));
  }
  return result;
}

/// Highest severity per day for the last [days] days (oldest first, today
/// last), counting only entries with one of [terms]. 0 = nothing recorded.
List<(DateTime, int)> severityByDay({
  required Iterable<String> terms,
  required List<DiaryEntry> entries,
  int days = 14,
  DateTime? today,
}) {
  final end = _day(today ?? DateTime.now());
  final wanted = terms.toSet();
  return [
    for (var i = days - 1; i >= 0; i--)
      () {
        final day = end.subtract(Duration(days: i));
        var top = 0;
        for (final e in entries) {
          if (_day(e.start) != day || !termsOf(e).any(wanted.contains)) continue;
          final v = e.intensity ?? 1;
          if (v > top) top = v;
        }
        return (day, top);
      }(),
  ];
}
