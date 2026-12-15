import 'package:material_ui/material_ui.dart';

import '../data/demo_report.dart';
import '../logic/alert_rules.dart';
import '../widgets/report_widgets.dart';

/// WEEK 4 — Side-effect report screen with dummy data.
/// Shows, for each symptom in a diary note, whether it is a known side
/// effect of the user's medicines, how common it is, and when to see a
/// doctor (alert rules in logic/alert_rules.dart).
/// Week 6: the dummy data is replaced by the backend's report.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Most serious symptoms first.
    final symptoms = [...demoReport.symptoms]
      ..sort((a, b) => alertFor(a).level.index.compareTo(alertFor(b).level.index));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Side-effect Report'),
        actions: [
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
          const Chip(
            avatar: Icon(Icons.science_outlined, size: 18),
            label: Text('Example data (not from the backend yet)'),
          ),
          const SizedBox(height: 8),
          SummaryBanner(symptoms: symptoms),
          const SizedBox(height: 8),
          Text('Medicines: ${demoMedicines.join(', ')}',
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          const Text('"$demoNote"', style: TextStyle(fontStyle: FontStyle.italic)),
          const SizedBox(height: 12),
          for (final s in symptoms) SymptomTile(symptom: s),
        ],
      ),
    );
  }
}
