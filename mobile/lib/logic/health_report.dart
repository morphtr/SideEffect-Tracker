import '../data/symptom_presets.dart';
import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../models/user_profile.dart';
import '../utils/date_format.dart';
import 'alert_rules.dart';
import 'note_analyzer.dart';

/// WEEK 6 — The health report the user can print / save as PDF, to show
/// a doctor: medicines + all diary entries with their results.

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _symptomsOf(DiaryEntry e) {
  final names = e.symptoms.map(presetLabel).toList();
  if (e.text.isNotEmpty) names.add('"${e.text}"');
  return names.join(', ');
}

/// "Headache: Common Side Effect; Chest pain: Serious Warning" (only for
/// entries that were analysed while the app was open).
String _resultsOf(DiaryEntry e) {
  final a = cachedAnalysis(e.id);
  if (a == null) return 'Not checked yet';
  if (a.report.symptoms.isEmpty) return 'No symptoms found';
  return a.report.symptoms
      .map((s) => '${s.displayName}: ${alertFor(s, intensity: e.intensity).title}')
      .join('; ');
}

/// Profile lines for the doctor: only what the user filled in.
List<(String, String)> _profileRows(UserProfile p) => [
      if (p.age != null) ('Age', '${p.age}'),
      if (p.gender != null) ('Gender', p.gender!),
      ('Allergies', p.allergies.isEmpty ? 'None entered' : p.allergies.join(', ')),
      ('Chronic conditions', p.conditions.isEmpty ? 'None entered' : p.conditions.join(', ')),
    ];

String _when(DiaryEntry e) =>
    e.startedAt == null ? formatDate(e.date) : '${formatDate(e.start)} ${formatTime(e.start)}';

/// A complete HTML page; it opens the print dialog by itself.
String buildReportHtml({
  required String userName,
  UserProfile profile = const UserProfile(),
  required List<Medicine> medicines,
  required List<DiaryEntry> entries,
}) {
  final rows = StringBuffer();
  for (final e in entries) {
    rows.write('<tr><td>${_esc(_when(e))}</td>'
        '<td>${_esc(_symptomsOf(e))}</td>'
        '<td class="n">${e.intensity == null ? '' : '${e.intensity}/10'}</td>'
        '<td>${e.medicine == null ? '' : _esc(e.medicine!)}</td>'
        '<td>${_esc(_resultsOf(e))}</td></tr>');
  }
  final meds = StringBuffer();
  for (final m in medicines) {
    meds.write('<tr><td><b>${_esc(m.name)}</b></td>'
        '<td>${_esc(m.dose ?? '')}</td>'
        '<td>${_esc(m.time ?? '')}</td>'
        '<td>${m.startDate == null ? '' : _esc(formatDate(m.startDate!))}</td></tr>');
  }

  return '''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<title>Health report – ${_esc(userName)}</title>
<style>
  body { font-family: "Segoe UI", Roboto, Arial, sans-serif; color: #1c2b2a; margin: 32px; }
  h1 { margin: 0; color: #0b5e57; } h2 { margin: 28px 0 8px; font-size: 18px; }
  .sub { color: #5f6f6d; margin: 4px 0 0; }
  table { border-collapse: collapse; width: 100%; font-size: 13px; }
  th, td { border-bottom: 1px solid #d5e3e1; padding: 6px 8px; text-align: left; vertical-align: top; }
  th { background: #e0f4f2; } td.n { text-align: right; white-space: nowrap; }
  .note { margin-top: 28px; font-size: 12px; color: #5f6f6d; }
  @media print { body { margin: 12mm; } }
</style></head>
<body>
  <h1>SideEffect Tracker — Health report</h1>
  <p class="sub">${_esc(userName)} · created ${_esc(formatDate(DateTime.now()))} ${_esc(formatTime(DateTime.now()))}</p>
  <h2>Profile</h2>
  <table>${_profileRows(profile).map((r) => '<tr><th style="width:30%">${_esc(r.$1)}</th><td>${_esc(r.$2)}</td></tr>').join()}</table>
  <h2>My medicines</h2>
  <table><tr><th>Medicine</th><th>Dose</th><th>Time</th><th>Started</th></tr>
  ${medicines.isEmpty ? '<tr><td colspan="4">No medicines.</td></tr>' : meds}</table>
  <h2>Symptom diary</h2>
  <table><tr><th>Started</th><th>Symptoms</th><th style="text-align:right">Severity</th><th>Linked medicine</th><th>Result</th></tr>
  ${entries.isEmpty ? '<tr><td colspan="5">No entries.</td></tr>' : rows}</table>
  <p class="note">Side-effect data: SIDER 4.1, OnSIDES and openFDA. Descriptions read by Gemini AI (or an
  offline word list). A linked medicine is the user's own choice, not proof that it caused the
  symptom. This report is not a diagnosis. Educational prototype — not medical advice.
  In an emergency call 112.</p>
  <script>window.onload = () => setTimeout(() => window.print(), 300);</script>
</body></html>''';
}

/// Plain-text version (copied to the clipboard where printing is not possible).
String buildReportText({
  required String userName,
  UserProfile profile = const UserProfile(),
  required List<Medicine> medicines,
  required List<DiaryEntry> entries,
}) {
  final b = StringBuffer('SideEffect Tracker - Health report ($userName)\n\nProfile:\n');
  for (final r in _profileRows(profile)) {
    b.writeln('- ${r.$1}: ${r.$2}');
  }
  b.writeln('\nMy medicines:');
  for (final m in medicines) {
    b.writeln(
        '- ${m.name}${m.dose == null ? '' : ', ${m.dose}'}${m.time == null ? '' : ', ${m.time}'}');
  }
  b.writeln('\nSymptom diary:');
  for (final e in entries) {
    b.writeln('- ${_when(e)}: ${_symptomsOf(e)}'
        '${e.intensity == null ? '' : ' (${e.intensity}/10)'} -> ${_resultsOf(e)}');
  }
  return b.toString();
}
