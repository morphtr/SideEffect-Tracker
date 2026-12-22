import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/medicine.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import 'medicine_detail_screen.dart';

/// WEEK 2 — Medicine list screen: add / delete medicines.
/// WEEK 5 — Connected to the backend: every new medicine is checked in the
/// SIDER database (spelling is corrected), and tapping a medicine shows its
/// real known side effects.
class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key, required this.api, this.refreshToken = 0});

  final ApiClient api;

  /// Changes every time the tab is opened: reload (e.g. "taken" was
  /// changed on the Home screen).
  final int refreshToken;

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final _storage = const LocalStorage();
  List<Medicine> _medicines = [];
  Set<String> _taken = {}; // ids taken today
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MedicineListScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    final meds = await _storage.loadMedicines();
    final taken = await _storage.loadTaken(DateTime.now());
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _taken = taken;
      _loading = false;
    });
  }

  Future<void> _save() => _storage.saveMedicines(_medicines);

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Puts a new or changed medicine in the list, sorted by name.
  void _putInList(Medicine medicine) {
    setState(() {
      _medicines.removeWhere((m) => m.id == medicine.id);
      _medicines.add(medicine);
      _medicines.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    });
    _save();
  }

  Future<void> _addMedicine() async {
    // Block duplicates by the typed name AND by the SIDER name
    // ("asprin" and "Aspirin" are the same medicine).
    final existing = {
      for (final m in _medicines) ...[
        m.name.toLowerCase(),
        if (m.matchedDrug != null) m.matchedDrug!.toLowerCase(),
      ],
    };
    final medicine = await showDialog<Medicine>(
      context: context,
      builder: (_) => AddMedicineDialog(existingNames: existing, api: widget.api),
    );
    if (medicine == null) return; // user pressed Cancel

    _putInList(medicine);
    if (!medicine.isChecked) {
      _showMessage('${medicine.name} added without checking (server offline).');
    }
  }

  /// For a medicine added while offline: try the server again.
  Future<void> _checkAgain(Medicine m) async {
    try {
      final info = await widget.api.getDrug(m.name, limit: 1);
      if (!mounted) return;
      if (info == null) {
        _showMessage('"${m.name}" is not in the drug database.');
        return;
      }
      _putInList(m.copyWith(matchedDrug: info.matchedDrug, sideEffectCount: info.count));
      _showMessage('${m.name} found: ${info.count} known side effects.');
    } on ApiException catch (e) {
      if (mounted) _showMessage(e.message);
    }
  }

  /// Week 6: "Mark taken" for today (tap again to undo).
  void _toggleTaken(Medicine m) {
    setState(() => _taken.contains(m.id) ? _taken.remove(m.id) : _taken.add(m.id));
    _storage.saveTaken(DateTime.now(), _taken);
  }

  void _openDetails(Medicine m) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MedicineDetailScreen(medicine: m, api: widget.api),
    ));
  }

  void _deleteMedicine(Medicine medicine) {
    final index = _medicines.indexWhere((m) => m.id == medicine.id);
    if (index == -1) return;
    setState(() => _medicines.removeAt(index));
    _save();

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${medicine.name} deleted'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () {
              setState(() => _medicines.insert(
                  min(index, _medicines.length), medicine));
              _save();
            },
          ),
        ),
      );
  }

  /// "09:00 · 500 mg · aspirin · 70 known side effects" or "Not checked yet".
  String _subtitle(Medicine m) {
    final parts = <String>[
      if (m.time != null) m.time!,
      if (m.dose != null && m.dose!.isNotEmpty) m.dose!,
      if (m.isChecked && m.matchedDrug!.toLowerCase() != m.name.toLowerCase())
        'SIDER: ${m.matchedDrug}',
      if (m.isChecked) '${m.sideEffectCount ?? 0} known side effects',
      if (!m.isChecked) 'Not checked yet - tap to check',
    ];
    return parts.isEmpty ? 'Added ${formatDate(m.addedAt)}' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Medicines')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addMedicine,
        icon: const Icon(Icons.add),
        label: const Text('Add medicine'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _medicines.isEmpty
              ? const _EmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount: _medicines.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Taken today: ${_medicines.where((m) => _taken.contains(m.id)).length}'
                          ' of ${_medicines.length}. Tap a medicine to see its real side effects.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      );
                    }
                    final m = _medicines[index - 1];
                    final taken = _taken.contains(m.id);
                    return Dismissible(
                      key: ValueKey(m.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: const Icon(Icons.delete_outline),
                      ),
                      onDismissed: (_) => _deleteMedicine(m),
                      child: Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                            child: Icon(
                                m.isChecked ? Icons.medication : Icons.cloud_off_outlined,
                                color: Theme.of(context).colorScheme.primary),
                          ),
                          title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(_subtitle(m)),
                          onTap: () => m.isChecked ? _openDetails(m) : _checkAgain(m),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              taken
                                  ? FilledButton.tonalIcon(
                                      onPressed: () => _toggleTaken(m),
                                      icon: const Icon(Icons.check, size: 18),
                                      label: const Text('Taken'),
                                    )
                                  : OutlinedButton(
                                      onPressed: () => _toggleTaken(m),
                                      child: const Text('Mark taken'),
                                    ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteMedicine(m),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.medication_outlined,
                size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            const Text('No medicines yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
              'Tap "Add medicine" to add the medicines you are taking.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog with a small form. Returns a new [Medicine] or null (cancel).
/// Week 5: before closing, the name is checked on the backend.
class AddMedicineDialog extends StatefulWidget {
  const AddMedicineDialog({
    super.key,
    required this.existingNames,
    required this.api,
  });

  /// Lower-case names already in the list, to block duplicates.
  final Set<String> existingNames;
  final ApiClient api;

  @override
  State<AddMedicineDialog> createState() => _AddMedicineDialogState();
}

class _AddMedicineDialogState extends State<AddMedicineDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _doseCtrl = TextEditingController();
  TimeOfDay? _time; // Week 6: when to take it (optional)

  bool _checking = false; // waiting for the server
  bool _offline = false; // server not reachable -> allow "Add anyway"
  String? _serverError; // e.g. "not found in the drug database"

  @override
  void dispose() {
    _nameCtrl.dispose();
    _doseCtrl.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Please enter a medicine name';
    if (name.length < 2) return 'Name is too short';
    if (widget.existingNames.contains(name.toLowerCase())) {
      return 'This medicine is already in your list';
    }
    return _serverError;
  }

  Medicine _newMedicine(String name, {String? matchedDrug, int? count}) {
    final dose = _doseCtrl.text.trim();
    return Medicine(
      id: newId(),
      name: name,
      dose: dose.isEmpty ? null : dose,
      addedAt: DateTime.now(),
      matchedDrug: matchedDrug,
      sideEffectCount: count,
      time: _time == null
          ? null
          : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
      helpText: 'When do you take it?',
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    setState(() => _serverError = null);
    if (!_formKey.currentState!.validate()) return;
    final typed = _nameCtrl.text.trim();

    // Server was offline and the user pressed "Add anyway".
    if (_offline) {
      Navigator.of(context).pop(_newMedicine(typed));
      return;
    }

    setState(() => _checking = true);
    try {
      // limit: 1 -> we only need the name and the count here.
      final info = await widget.api.getDrug(typed, limit: 1);
      if (!mounted) return;

      if (info == null) {
        // SIDER uses generic (US) names: Parol / paracetamol = acetaminophen.
        _serverError = 'Not found in the drug database. Use the generic '
            'name (e.g. acetaminophen for Parol / paracetamol).';
      } else if (widget.existingNames.contains(info.matchedDrug.toLowerCase())) {
        _serverError = 'Already in your list (as ${info.matchedDrug})';
      } else {
        // Spelling mistake fixed by the server: show the correct name.
        final name = info.typoCorrected
            ? info.matchedDrug[0].toUpperCase() + info.matchedDrug.substring(1)
            : typed;
        Navigator.of(context).pop(
          _newMedicine(name, matchedDrug: info.matchedDrug, count: info.count),
        );
        return;
      }
      setState(() => _checking = false);
      _formKey.currentState!.validate(); // shows _serverError under the field
    } on ApiException {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _offline = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add medicine'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Medicine name *',
                hintText: 'e.g. Aspirin',
                errorMaxLines: 3, // long server messages must not be cut
              ),
              validator: _validateName,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _doseCtrl,
              decoration: const InputDecoration(
                labelText: 'Dose (optional)',
                hintText: 'e.g. 500 mg, twice a day',
              ),
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(_time == null ? 'Time (optional)' : 'Take at ${_time!.format(context)}'),
              ),
            ),
            if (_offline) ...[
              const SizedBox(height: 16),
              Text(
                'Cannot reach the server, so the name cannot be checked. '
                'You can add it now and check it later.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _checking ? null : _submit,
          child: _checking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_offline ? 'Add anyway' : 'Add'),
        ),
      ],
    );
  }
}
