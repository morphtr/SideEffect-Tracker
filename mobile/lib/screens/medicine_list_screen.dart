import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/medicine.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';

/// WEEK 2 — Medicine list screen: add / delete medicines (no backend yet).
class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key});

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final _storage = const LocalStorage();
  List<Medicine> _medicines = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final meds = await _storage.loadMedicines();
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _loading = false;
    });
  }

  Future<void> _save() => _storage.saveMedicines(_medicines);

  Future<void> _addMedicine() async {
    final existing = _medicines.map((m) => m.name.toLowerCase()).toSet();
    final medicine = await showDialog<Medicine>(
      context: context,
      builder: (_) => AddMedicineDialog(existingNames: existing),
    );
    if (medicine == null) return; // user pressed Cancel

    setState(() {
      _medicines.add(medicine);
      _medicines.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    });
    await _save();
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
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: _medicines.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final m = _medicines[i];
                    return Dismissible(
                      key: ValueKey(m.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Theme.of(context).colorScheme.errorContainer,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: const Icon(Icons.delete_outline),
                      ),
                      onDismissed: (_) => _deleteMedicine(m),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.medication),
                        ),
                        title: Text(m.name),
                        subtitle: Text(
                          (m.dose != null && m.dose!.isNotEmpty)
                              ? m.dose!
                              : 'Added ${formatDate(m.addedAt)}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteMedicine(m),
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
class AddMedicineDialog extends StatefulWidget {
  const AddMedicineDialog({super.key, required this.existingNames});

  /// Lower-case names already in the list, to block duplicates.
  final Set<String> existingNames;

  @override
  State<AddMedicineDialog> createState() => _AddMedicineDialogState();
}

class _AddMedicineDialogState extends State<AddMedicineDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _doseCtrl = TextEditingController();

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
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final dose = _doseCtrl.text.trim();
    Navigator.of(context).pop(
      Medicine(
        id: newId(),
        name: _nameCtrl.text.trim(),
        dose: dose.isEmpty ? null : dose,
        addedAt: DateTime.now(),
      ),
    );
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
