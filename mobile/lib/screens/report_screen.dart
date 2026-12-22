import 'package:material_ui/material_ui.dart';

import '../data/demo_report.dart';
import '../logic/alert_rules.dart';
import '../logic/note_analyzer.dart';
import '../models/diary_entry.dart';
import '../models/drug_info.dart';
import '../models/report.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import '../widgets/report_widgets.dart';

/// Side-effect report screen.
///
/// WEEK 6 — "My note": the user's own diary note is analysed by the whole
/// team's pipeline (see logic/note_analyzer.dart): Gemini finds the
/// symptoms (Student 2), the backend checks them against the user's
/// medicines in SIDER + openFDA (Student 1), and the alert rules of Week 4
/// decide what to tell the user (Student 3).
///
/// WEEK 4 — "Example": a fixed example note, checked against the user's
/// medicines (real SIDER data). The red-flag switch shows rule 1.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.api,
    this.initialEntryId,
    this.onAddMedicine,
    this.onWriteNote,
  });

  final ApiClient api;

  /// The diary note to open (set when "Analyze" is pressed in the diary).
  final String? initialEntryId;

  /// Opens the Medicines / Diary tab (from the empty states).
  final VoidCallback? onAddMedicine;
  final VoidCallback? onWriteNote;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

enum _Mode { note, example }

class _ReportScreenState extends State<ReportScreen> {
  final _storage = const LocalStorage();

  /// Results stay while the app is open, so Gemini is not asked again
  /// every time the tab is opened. Key: note id + medicines.
  static final _cache = <String, NoteAnalysis>{};

  bool _loading = true;
  _Mode _mode = _Mode.note;
  List<DiaryEntry> _entries = [];
  List<String> _medicines = [];
  DiaryEntry? _entry;

  // "My note" mode
  NoteAnalysis? _analysis;
  String? _error;

  // "Example" mode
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
    final entries = await _storage.loadDiaryEntries()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
      });
    _medicines = saved.map((m) => m.apiName).toList();
    _entries = entries;
    if (entries.isEmpty) {
      _mode = _Mode.example;
      _entry = null;
    } else {
      _entry = entries.firstWhere((e) => e.id == widget.initialEntryId,
          orElse: () => _entry != null
              ? entries.firstWhere((e) => e.id == _entry!.id, orElse: () => entries.first)
              : entries.first);
    }
    if (_mode == _Mode.note) {
      await _analyse();
    } else {
      await _buildExample();
    }
  }

  // ---------------- WEEK 6: the user's note ----------------

  Future<void> _analyse({bool force = false}) async {
    final entry = _entry;
    if (entry == null || _medicines.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final key = '${entry.id}|${_medicines.join(',')}';
    if (force) _cache.remove(key);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = _cache[key] ?? await analyzeNote(widget.api, _medicines, entry.text);
      _cache[key] = result;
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

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Side-effect Report'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => _mode == _Mode.note ? _analyse(force: true) : _buildExample(),
          ),
          IconButton(
            tooltip: 'Alert rules',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAlertRulesDialog(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          SegmentedButton<_Mode>(
            segments: const [
              ButtonSegment(value: _Mode.note, label: Text('My note'), icon: Icon(Icons.edit_note)),
              ButtonSegment(value: _Mode.example, label: Text('Example'), icon: Icon(Icons.science_outlined)),
            ],
            selected: {_mode},
            onSelectionChanged: (s) {
              setState(() => _mode = s.first);
              _mode == _Mode.note ? _analyse() : _buildExample();
            },
          ),
          const SizedBox(height: 12),
          if (_mode == _Mode.note) ..._noteView(context) else ..._exampleView(context),
        ],
      ),
    );
  }

  List<Widget> _noteView(BuildContext context) {
    if (_entries.isEmpty) {
      return [
        EmptyStateCard(
          icon: Icons.edit_note,
          title: 'No diary notes yet',
          text: 'Write how you feel in the Diary, then press Analyze.',
          action: widget.onWriteNote == null
              ? null
              : FilledButton.icon(
                  onPressed: widget.onWriteNote,
                  icon: const Icon(Icons.edit),
                  label: const Text('Write a note')),
        ),
      ];
    }
    final entry = _entry!;
    return [
      DropdownButtonFormField<String>(
        key: ValueKey(entry.id),
        initialValue: entry.id,
        isExpanded: true,
        decoration: const InputDecoration(
            labelText: 'Diary note', border: OutlineInputBorder()),
        items: [
          for (final e in _entries)
            DropdownMenuItem(
              value: e.id,
              child: Text('${friendlyDate(e.date)} · ${e.text}',
                  overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (id) {
          setState(() => _entry = _entries.firstWhere((e) => e.id == id));
          _analyse();
        },
      ),
      const SizedBox(height: 8),
      Text('"${entry.text}"', style: const TextStyle(fontStyle: FontStyle.italic)),
      const SizedBox(height: 12),
      if (_medicines.isEmpty)
        EmptyStateCard(
          icon: Icons.medication_outlined,
          title: 'Add your medicines first',
          text: 'The note is checked against the medicines you take.',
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
          title: 'Could not analyse the note',
          text: _error!,
          action: OutlinedButton.icon(
              onPressed: () => _analyse(force: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Try again')),
        )
      else if (_analysis != null)
        ..._analysisView(context, _analysis!),
    ];
  }

  List<Widget> _analysisView(BuildContext context, NoteAnalysis a) {
    final symptoms = [...a.report.symptoms]
      ..sort((x, y) => alertFor(x).level.index.compareTo(alertFor(y).level.index));
    final gemini = a.source == AnalysisSource.gemini;
    return [
      SourceBanner(gemini: gemini),
      const SizedBox(height: 12),
      SummaryBanner(symptoms: symptoms),
      const SizedBox(height: 12),
      Text('Medicines: ${_medicines.join(', ')}',
          style: Theme.of(context).textTheme.labelLarge),
      if (a.medicinesNotFound.isNotEmpty)
        Text('Not in SIDER: ${a.medicinesNotFound.join(', ')}',
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (a.found.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(gemini ? 'Symptoms found by Gemini' : 'Symptoms found (offline)',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in a.found)
              Chip(
                visualDensity: VisualDensity.compact,
                label: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(f.text),
                  if (f.term != null && f.term!.toLowerCase() != f.text.toLowerCase()) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.arrow_forward, size: 14),
                    ),
                    Text(f.term!, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ]),
              ),
          ],
        ),
      ],
      if (symptoms.isNotEmpty) ...[
        const SizedBox(height: 12),
        AlertLevelChart(symptoms: symptoms),
        const SizedBox(height: 8),
        for (final s in symptoms) SymptomTile(symptom: s),
      ],
    ];
  }

  List<Widget> _exampleView(BuildContext context) {
    if (_loading) return [const AnalysingCard()];
    final symptoms = [..._exampleSymptoms]
      ..sort((a, b) => alertFor(a).level.index.compareTo(alertFor(b).level.index));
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
        child: Chip(
          avatar: const Icon(Icons.science_outlined, size: 18),
          label: Text(chip),
        ),
      ),
      const SizedBox(height: 8),
      SummaryBanner(symptoms: symptoms),
      const SizedBox(height: 8),
      Text('Medicines: ${_exampleMedicines.join(', ')}',
          style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Text('"$demoNote${_showRedFlag ? ' $redFlagNote' : ''}"',
          style: const TextStyle(fontStyle: FontStyle.italic)),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Add a red-flag example (chest pain)'),
        subtitle: const Text('Shows alert rule 1: see a doctor'),
        value: _showRedFlag,
        onChanged: (value) {
          _showRedFlag = value;
          _buildExample();
        },
      ),
      AlertLevelChart(symptoms: symptoms),
      const SizedBox(height: 8),
      for (final s in symptoms) SymptomTile(symptom: s),
    ];
  }
}
