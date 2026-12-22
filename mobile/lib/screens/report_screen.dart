import 'package:material_ui/material_ui.dart';

import '../data/demo_report.dart';
import '../data/symptom_presets.dart';
import '../logic/alert_rules.dart';
import '../logic/health_report.dart';
import '../logic/note_analyzer.dart';
import '../models/diary_entry.dart';
import '../models/drug_info.dart';
import '../models/medicine.dart';
import '../logic/symptom_history.dart';
import '../models/user_profile.dart';
import '../models/report.dart';
import '../services/api_client.dart';
import '../services/export/export.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/report_widgets.dart';

/// Side Effect Report — the most important screen of the app.
///
/// WEEK 6 — A diary entry is checked by the whole team's pipeline (see
/// logic/note_analyzer.dart): the symptom buttons and Gemini's symptoms
/// from the description (Student 2) are checked against the user's
/// medicines in SIDER + openFDA (Student 1), and the alert rules
/// (Student 3) sort every symptom into Serious Warning / Common / Rare /
/// Unknown. Serious warnings are always shown first.
///
/// WEEK 4 — Example (only from the demo menu, "?example=1"): a fixed example
/// note, checked against the user's medicines (real SIDER data). The switch
/// adds a red-flag symptom.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.api,
    this.userName = 'User',
    this.initialEntryId,
    this.onAddMedicine,
    this.onWriteNote,
    this.exampleOnly = false,
  });

  final ApiClient api;
  final String userName;

  /// The diary entry to open (newest if null).
  final String? initialEntryId;

  /// Opens My Medicines / Daily Diary (from the empty states).
  final VoidCallback? onAddMedicine;
  final VoidCallback? onWriteNote;

  /// Week 4 demo: show only the fixed example report.
  final bool exampleOnly;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _storage = const LocalStorage();

  bool _loading = true;
  List<DiaryEntry> _entries = [];
  List<Medicine> _medicineList = [];
  UserProfile _profile = const UserProfile();
  List<String> _medicines = [];
  DiaryEntry? _entry;

  NoteAnalysis? _analysis;
  String? _error;

  // Week 4 example
  bool _showRedFlag = false;
  bool _usingDummyData = false;
  List<String> _exampleMedicines = [];
  List<SymptomResult> _exampleSymptoms = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final saved = await _storage.loadMedicines();
    _profile = await _storage.loadProfile();
    final entries = await _storage.loadDiaryEntries()
      ..sort((a, b) {
        final byStart = b.start.compareTo(a.start);
        return byStart != 0 ? byStart : b.createdAt.compareTo(a.createdAt);
      });
    _medicineList = saved;
    _medicines = saved.map((m) => m.apiName).toList();
    _entries = entries;
    _entry = entries.isEmpty
        ? null
        : entries.firstWhere((e) => e.id == widget.initialEntryId, orElse: () => entries.first);
    if (widget.exampleOnly) {
      await _buildExample();
    } else {
      await _analyse();
    }
  }

  Future<void> _analyse({bool force = false}) async {
    final entry = _entry;
    if (entry == null || _medicines.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await analyzeEntry(widget.api, entry, _medicines, force: force);
      if (!mounted) return;
      setState(() {
        _analysis = result;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _analysis = null;
        _error = e.message;
        _loading = false;
      });
    }
  }

  // ---------------- WEEK 4: the example note ----------------

  Future<void> _buildExample() async {
    setState(() => _loading = true);
    final names = _medicines.isEmpty ? [...demoMedicines] : [..._medicines];
    final wanted = [...exampleSymptoms, if (_showRedFlag) redFlagSymptom];

    List<SymptomResult> symptoms;
    var dummy = false;
    try {
      final drugs = <String, DrugInfo?>{};
      for (final name in names) {
        drugs[name] = await widget.api.getDrug(name);
      }
      symptoms = [
        for (final (text, term) in wanted)
          SymptomResult(
            text: text,
            term: term,
            matches: [for (final name in names) _exampleMatch(name, drugs[name], term)],
          ),
      ];
    } on ApiException {
      dummy = true;
      symptoms = [...demoReport.symptoms, if (_showRedFlag) demoRedFlag];
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _usingDummyData = dummy;
      _exampleMedicines = dummy ? demoMedicines : names;
      _exampleSymptoms = symptoms;
    });
  }

  DrugMatch _exampleMatch(String name, DrugInfo? drug, String term) {
    if (drug == null) return DrugMatch(drug: name, known: false);
    for (final effect in drug.sideEffects) {
      if (effect.name.toLowerCase() == term.toLowerCase()) {
        return effect.toMatch(drug.matchedDrug);
      }
    }
    return DrugMatch(drug: drug.matchedDrug, known: false);
  }

  // ---------------- export ----------------

  Future<void> _print() async {
    final opened = await printHtml(
      buildReportHtml(
          userName: widget.userName,
          profile: _profile,
          medicines: _medicineList,
          entries: _entries),
      plainText: buildReportText(
          userName: widget.userName,
          profile: _profile,
          medicines: _medicineList,
          entries: _entries),
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Report copied to the clipboard.')));
    }
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.exampleOnly ? 'Example Report (Week 4)' : 'Side Effect Report'),
        actions: [
          IconButton(
            tooltip: 'How results are sorted',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAlertRulesDialog(context),
          ),
        ],
      ),
      body: Column(children: [
        // A warning sign stays on screen while the user scrolls the report.
        if (!widget.exampleOnly &&
            !_loading &&
            _analysis != null &&
            mostSerious(_analysis!.report.symptoms) == AlertLevel.serious)
          Container(
            key: const ValueKey('pinned-warning'),
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            decoration: BoxDecoration(
              color: AppColors.seriousStrong,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: const Row(children: [
              Icon(Icons.local_hospital, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text('Warning sign: see a doctor today',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              Call112Button(compact: true),
            ]),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: widget.exampleOnly ? _exampleView(context) : _entryView(context),
          ),
        ),
      ]),
    );
  }

  List<Widget> _entryView(BuildContext context) {
    if (_entries.isEmpty) {
      return [
        EmptyStateCard(
          icon: Icons.edit_note,
          title: 'No notes yet',
          text: 'Write how you feel in the Daily Diary. Your report appears here.',
          action: widget.onWriteNote == null
              ? null
              : FilledButton.icon(
                  onPressed: widget.onWriteNote,
                  icon: const Icon(Icons.add),
                  label: const Text('Write a note')),
        ),
      ];
    }
    final entry = _entry!;
    return [
      AppPanel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(entry.id),
              initialValue: entry.id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Symptom entry'),
              items: [
                for (final e in _entries)
                  DropdownMenuItem(
                    value: e.id,
                    child: Text('${friendlyDate(e.start)}: ${_entryTitle(e)}',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (id) {
                setState(() => _entry = _entries.firstWhere((e) => e.id == id));
                _analyse();
              },
            ),
            const SizedBox(height: 12),
            _entryFacts(context, entry),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_medicines.isEmpty)
        EmptyStateCard(
          icon: Icons.medication_outlined,
          title: 'Add your medicines first',
          text: 'Your symptoms are compared with the side effects of your medicines.',
          action: widget.onAddMedicine == null
              ? null
              : FilledButton.icon(
                  onPressed: widget.onAddMedicine,
                  icon: const Icon(Icons.add),
                  label: const Text('Add medicine')),
        )
      else if (_loading)
        const AnalysingCard()
      else if (_error != null)
        EmptyStateCard(
          icon: Icons.cloud_off,
          title: 'Could not check this entry',
          text: _error!,
          action: OutlinedButton.icon(
              onPressed: () => _analyse(force: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Try again')),
        )
      else if (_analysis != null)
        ..._results(context, _analysis!, entry),
    ];
  }

  /// "Your history": how often these symptoms were recorded, how long after
  /// the linked medicine was started, and a 14-day severity chart.
  List<Widget> _history(DiaryEntry entry, List<SymptomResult> symptoms) {
    final terms = {
      for (final s in symptoms)
        if (s.term != null) s.term!,
    };
    if (terms.isEmpty) return [];
    final history =
        symptomHistory(current: entry, terms: terms, entries: _entries, medicines: _medicineList);
    if (history.isEmpty) return [];
    return [
      SymptomHistoryPanel(
        lines: [for (final h in history) (presetLabel(h.term), h.sentence)],
        days: severityByDay(terms: terms, entries: _entries),
      ),
      const SizedBox(height: 16),
    ];
  }

  String _entryTitle(DiaryEntry e) =>
      e.symptoms.isNotEmpty ? e.symptoms.map(presetLabel).join(', ') : e.text;

  Widget _entryFacts(BuildContext context, DiaryEntry e) {
    final facts = [
      (
        Icons.schedule,
        e.startedAt == null
            ? friendlyDate(e.date)
            : '${friendlyDate(e.start)}, ${formatTime(e.start)}'
      ),
      if (e.intensity != null) (Icons.speed, 'Severity ${e.intensity}/10'),
      if (e.medicine != null) (Icons.medication_outlined, 'Linked to ${e.medicine}'),
    ];
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 14, runSpacing: 6, children: [
          for (final (icon, text) in facts)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: AppColors.muted),
              const SizedBox(width: 5),
              Text(text, style: small?.copyWith(color: AppColors.muted)),
            ]),
        ]),
        if (e.text.isNotEmpty && e.symptoms.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('"${e.text}"', style: small?.copyWith(fontStyle: FontStyle.italic)),
        ],
      ],
    );
  }

  List<Widget> _results(BuildContext context, NoteAnalysis a, DiaryEntry entry) {
    final symptoms = a.report.symptoms;
    final byLevel = <AlertLevel, List<SymptomResult>>{};
    for (final s in symptoms) {
      byLevel.putIfAbsent(alertFor(s).level, () => []).add(s);
    }
    return [
      Text('Is this symptom caused by my medicine?',
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      ReportSummary(symptoms: symptoms),
      if (a.source != AnalysisSource.selected) ...[
        const SizedBox(height: 10),
        SourceLine(gemini: a.source == AnalysisSource.gemini),
      ],
      if (a.medicinesNotFound.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              'No side-effect data found for: ${a.medicinesNotFound.join(', ')}. '
              'These medicines could not be checked.',
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      const SizedBox(height: 24),
      for (final level in reportOrder)
        if (byLevel[level] != null) ...[
          Row(children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: styleFor(level).color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${_sectionTitle(level)} (${byLevel[level]!.length})',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
          ]),
          const SizedBox(height: 10),
          for (final s in byLevel[level]!)
            ResultCard(
              symptom: s,
              intensity: entry.intensity,
              label: entry.symptoms.contains(s.term) ? presetLabel(s.term!) : null,
            ),
          const SizedBox(height: 12),
        ],
      ..._history(entry, symptoms),
      const ReportNote(),
      const SizedBox(height: 20),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(backgroundColor: AppColors.surface),
        onPressed: _print,
        icon: const Icon(Icons.print_outlined),
        label: const Text('Print / Save PDF for your doctor'),
      ),
    ];
  }

  String _sectionTitle(AlertLevel level) => switch (level) {
        AlertLevel.serious => 'Serious Warnings',
        AlertLevel.common => 'Common Side Effects',
        AlertLevel.rare => 'Rare Side Effects',
        AlertLevel.unknown => 'Unknown',
      };

  List<Widget> _exampleView(BuildContext context) {
    if (_loading) return [const AnalysingCard()];
    final symptoms = [..._exampleSymptoms]..sort((a, b) =>
        reportOrder.indexOf(alertFor(a).level).compareTo(reportOrder.indexOf(alertFor(b).level)));
    final String chip;
    if (_usingDummyData) {
      chip = 'Example data (no server)';
    } else if (_medicines.isEmpty) {
      chip = 'Example note, example medicines';
    } else {
      chip = 'Example note, your medicines';
    }
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: Chip(avatar: const Icon(Icons.science_outlined, size: 18), label: Text(chip)),
      ),
      const SizedBox(height: 8),
      Text('Medicines: ${_exampleMedicines.join(', ')}',
          style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Text('"$demoNote${_showRedFlag ? ' $redFlagNote' : ''}"',
          style: const TextStyle(fontStyle: FontStyle.italic)),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Add a red-flag example (chest pain)'),
        subtitle: const Text('Shows the Serious Warning rule'),
        value: _showRedFlag,
        onChanged: (value) {
          _showRedFlag = value;
          _buildExample();
        },
      ),
      const SizedBox(height: 8),
      ReportSummary(symptoms: symptoms),
      const SizedBox(height: 16),
      for (final s in symptoms) ResultCard(symptom: s),
      const ReportNote(),
    ];
  }
}
