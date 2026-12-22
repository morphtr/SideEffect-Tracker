import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../utils/date_format.dart';
import 'alert_rules.dart';
import 'note_analyzer.dart';

/// WEEK 6 — Builds the health report that the user can print / save as PDF
/// (HTML) or download as a spreadsheet (CSV), to show a doctor.

/// Short words for the most serious alert of a note.
String alertWord(AlertLevel? level) {
  switch (level) {
    case AlertLevel.seeDoctor:
      return 'See a doctor';
    case AlertLevel.rare:
      return 'Rare side effect';
    case AlertLevel.knownUnknownFrequency:
      return 'Known side effect';
    case AlertLevel.common:
      return 'Common side effect';
    case AlertLevel.notKnown:
      return 'Not a known side effect';
    case null:
      return '';
  }
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

double? averageIntensity(List<DiaryEntry> entries) {
  final values = entries.map((e) => e.intensity).whereType<int>().toList();
  if (values.isEmpty) return null;
  return values.reduce((a, b) => a + b) / values.length;
}

String _symptomsOf(DiaryEntry e) {
  final a = cachedAnalysis(e.id);
  if (a == null) return '';
  return a.report.symptoms.map((s) => s.displayName).join(', ');
}

String _alertOf(DiaryEntry e) {
  final a = cachedAnalysis(e.id);
  return a == null ? '' : alertWord(mostSerious(a.report.symptoms));
}

/// A complete HTML page; it opens the print dialog by itself.
String buildReportHtml({
  required String userName,
  required List<Medicine> medicines,
  required List<DiaryEntry> entries,
}) {
  final avg = averageIntensity(entries);
  final rows = StringBuffer();
  for (final e in entries) {
    rows.write('<tr><td>${_esc(formatDate(e.date))}</td>'
        '<td>${_esc(e.text)}</td>'
        '<td>${e.bodyArea == null ? '' : _esc(e.bodyArea!)}</td>'
        '<td class="n">${e.intensity == null ? '' : '${e.intensity}/10'}</td>'
        '<td>${e.medicine == null ? '' : _esc(e.medicine!)}</td>'
        '<td>${_esc(_symptomsOf(e))}</td>'
        '<td>${_esc(_alertOf(e))}</td></tr>');
  }
  final meds = StringBuffer();
  for (final m in medicines) {
    meds.write('<tr><td><b>${_esc(m.name)}</b></td>'
        '<td>${_esc(m.dose ?? '')}</td>'
        '<td>${_esc(m.time ?? '')}</td>'
        '<td>${_esc(m.matchedDrug ?? 'not checked')}</td>'
        '<td class="n">${m.sideEffectCount ?? ''}</td></tr>');
  }

  return '''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<title>Health report – ${_esc(userName)}</title>
<style>
  body { font-family: "Segoe UI", Roboto, Arial, sans-serif; color: #1c2b2a; margin: 32px; }
  h1 { margin: 0; color: #00695c; } h2 { margin: 28px 0 8px; font-size: 18px; }
  .sub { color: #5f6f6d; margin: 4px 0 0; }
  .cards { display: flex; gap: 12px; margin-top: 18px; }
  .card { border: 1px solid #d5e3e1; border-radius: 10px; padding: 10px 16px; min-width: 120px; }
  .card b { display: block; font-size: 24px; color: #00695c; }
  table { border-collapse: collapse; width: 100%; font-size: 13px; }
  th, td { border-bottom: 1px solid #d5e3e1; padding: 6px 8px; text-align: left; vertical-align: top; }
  th { background: #e0f2f1; } td.n { text-align: right; white-space: nowrap; }
  .note { margin-top: 28px; font-size: 12px; color: #5f6f6d; }
  @media print { body { margin: 12mm; } }
</style></head>
<body>
  <h1>SideEffect Tracker — Health report</h1>
  <p class="sub">${_esc(userName)} · created ${_esc(formatDate(DateTime.now()))} ${_esc(formatTime(DateTime.now()))}</p>
  <div class="cards">
    <div class="card"><b>${entries.length}</b>diary notes</div>
    <div class="card"><b>${avg == null ? '–' : avg.toStringAsFixed(1)}</b>average intensity</div>
    <div class="card"><b>${medicines.length}</b>medicines</div>
  </div>
  <h2>Medicines</h2>
  <table><tr><th>Medicine</th><th>Dose</th><th>Time</th><th>SIDER name</th><th style="text-align:right">Known side effects</th></tr>
  ${medicines.isEmpty ? '<tr><td colspan="5">No medicines.</td></tr>' : meds}</table>
  <h2>Symptom diary</h2>
  <table><tr><th>Day</th><th>Note</th><th>Area</th><th style="text-align:right">Intensity</th><th>Medicine</th><th>Symptoms found</th><th>Alert</th></tr>
  ${entries.isEmpty ? '<tr><td colspan="7">No notes.</td></tr>' : rows}</table>
  <p class="note">Side-effect data: SIDER 4.1 and openFDA. Symptoms found by Gemini (or the offline word list).
  A note linked to a medicine is the user's own choice, not proof that the medicine caused it.<br>
  Educational prototype — not medical advice. In an emergency call 112.</p>
  <script>window.onload = () => setTimeout(() => window.print(), 300);</script>
</body></html>''';
}

/// Plain-text version (copied to the clipboard where printing is not possible).
String buildReportText({
  required String userName,
  required List<Medicine> medicines,
  required List<DiaryEntry> entries,
}) {
  final b = StringBuffer('SideEffect Tracker - Health report ($userName)\n\nMedicines:\n');
  for (final m in medicines) {
    b.writeln('- ${m.name}${m.dose == null ? '' : ', ${m.dose}'}${m.time == null ? '' : ', ${m.time}'}');
  }
  b.writeln('\nSymptom diary:');
  for (final e in entries) {
    b.writeln('- ${formatDate(e.date)}: ${e.text}'
        '${e.intensity == null ? '' : ' (${e.intensity}/10)'}'
        '${_alertOf(e).isEmpty ? '' : ' -> ${_alertOf(e)}'}');
  }
  return b.toString();
}

String _csvCell(String s) =>
    s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;

/// One row per diary note.
String buildEntriesCsv(List<DiaryEntry> entries) {
  final b = StringBuffer('date,note,body_area,intensity,medicine,symptoms_found,alert\n');
  for (final e in entries) {
    b.writeln([
      LocalDateKey.of(e.date),
      e.text,
      e.bodyArea ?? '',
      e.intensity?.toString() ?? '',
      e.medicine ?? '',
      _symptomsOf(e),
      _alertOf(e),
    ].map(_csvCell).join(','));
  }
  return b.toString();
}

/// "2026-12-22"
class LocalDateKey {
  static String of(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
