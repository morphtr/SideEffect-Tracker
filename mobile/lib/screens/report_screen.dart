import 'package:material_ui/material_ui.dart';

import '../data/demo_report.dart';
import '../logic/alert_rules.dart';
import '../models/drug_info.dart';
import '../models/report.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../widgets/report_widgets.dart';

/// WEEK 4 — Side-effect report screen (alert rules in logic/alert_rules.dart).
/// Shows, for each symptom in a diary note, whether it is a known side
/// effect of the user's medicines, how common it is, and when to see a
/// doctor.
///
/// Fix after the mid-point demo:
///  * The medicines are the user's OWN medicines (Medicines tab), and
///    whether a symptom is a known side effect comes from the real SIDER
///    data of the backend (the same call the medicine list uses).
///  * The note is still an example note (Week 6 connects it to the diary).
///    It no longer contains "chest pain", so adding a medicine does not
///    always end in "See a doctor". The red-flag example can be turned on
///    with a switch, to show alert rule 1.
///  * If the server cannot be reached, the old dummy data is shown.
/// Week 6: the example note is replaced by the user's diary note.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _storage = const LocalStorage();

  bool _loading = true;
  bool _showRedFlag = false;
  bool _usingDummyData = false;
  bool _usingExampleMedicines = false;
  List<String> _medicineNames = [];
  List<SymptomResult> _symptoms = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Builds the report: example symptoms x the user's medicines.
  Future<void> _load() async {
    setState(() => _loading = true);

    final saved = await _storage.loadMedicines();
    final names = saved.map((m) => m.apiName).toList();
    final exampleMeds = names.isEmpty;
    if (exampleMeds) names.addAll(demoMedicines);

    final wanted = [...exampleSymptoms, if (_showRedFlag) redFlagSymptom];

    List<SymptomResult> symptoms;
    var dummy = false;
    try {
      // Side effects of every medicine, from the backend (SIDER).
      final drugs = <String, DrugInfo?>{};
      for (final name in names) {
        drugs[name] = await widget.api.getDrug(name);
      }
      symptoms = [
        for (final (text, term) in wanted)
          SymptomResult(
            text: text,
            term: term,
            matches: [
              for (final name in names) _matchFor(name, drugs[name], term),
            ],
          ),
      ];
    } on ApiException {
      // No server: fall back to the Week 4 dummy data.
      dummy = true;
      symptoms = [...demoReport.symptoms, if (_showRedFlag) demoRedFlag];
    }

    if (!mounted) return;
    setState(() {
      _loading = false;
      _usingDummyData = dummy;
      _usingExampleMedicines = exampleMeds || dummy;
      _medicineNames = dummy ? demoMedicines : names;
      _symptoms = symptoms;
    });
  }

  /// Is [term] in the side-effect list of this drug? With which frequency?
  DrugMatch _matchFor(String name, DrugInfo? drug, String term) {
    if (drug == null) return DrugMatch(drug: name, known: false);
    for (final effect in drug.sideEffects) {
      if (effect.name.toLowerCase() == term.toLowerCase()) {
        return effect.toMatch(drug.matchedDrug);
      }
    }
    return DrugMatch(drug: drug.matchedDrug, known: false);
  }

  @override
  Widget build(BuildContext context) {
    // Most serious symptoms first.
    final symptoms = [..._symptoms]
      ..sort((a, b) => alertFor(a).level.index.compareTo(alertFor(b).level.index));

    final String chip;
    if (_usingDummyData) {
      chip = 'Example data (no server)';
    } else if (_usingExampleMedicines) {
      chip = 'Example note, example medicines';
    } else {
      chip = 'Example note, your medicines';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Side-effect Report'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
          IconButton(
            tooltip: 'Alert rules',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAlertRulesDialog(context),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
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
                Text('Medicines: ${_medicineNames.join(', ')}',
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(
                  '"$demoNote${_showRedFlag ? ' $redFlagNote' : ''}"',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Add a red-flag example (chest pain)'),
                  subtitle: const Text('Shows alert rule 1: see a doctor'),
                  value: _showRedFlag,
                  onChanged: (value) {
                    _showRedFlag = value;
                    _load();
                  },
                ),
                const SizedBox(height: 4),
                for (final s in symptoms) SymptomTile(symptom: s),
              ],
            ),
    );
  }
}
