import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/medicine.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/report_widgets.dart';
import 'medicine_detail_screen.dart';

/// WEEK 2 — Medicine list: add, edit and delete medicines.
/// WEEK 5 — Connected to the backend: every new medicine is checked in the
/// SIDER database (spelling is corrected), and tapping a medicine shows its
/// real known side effects.
class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key, required this.api, this.refreshToken = 0});

  final ApiClient api;

  /// Changes every time the tab is opened: reload.
  final int refreshToken;

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final _storage = const LocalStorage();
  List<Medicine> _medicines = [];
  Set<String> _taken = {}; // IDs marked "Taken" today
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
      _taken = taken.where((id) => meds.any((m) => m.id == id)).toSet();
      _loading = false;
    });
  }

  /// "Taken" button on a Today card: tap again to undo.
  void _toggleTaken(Medicine m) {
    setState(() => _taken.contains(m.id) ? _taken.remove(m.id) : _taken.add(m.id));
    _storage.saveTaken(DateTime.now(), _taken);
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
      final index = _medicines.indexWhere((m) => m.id == medicine.id);
      if (index == -1) {
        _medicines.add(medicine);
      } else {
        _medicines[index] = medicine;
      }
      _medicines.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    });
    _save();
  }

  /// Names already in the list (typed name and SIDER name), to block
  /// duplicates. [except] = the medicine being edited.
  Set<String> _existingNames({Medicine? except}) => {
        for (final m in _medicines)
          if (m.id != except?.id) ...[
            m.name.toLowerCase(),
            if (m.matchedDrug != null) m.matchedDrug!.toLowerCase(),
          ],
      };

  Future<void> _addOrEdit([Medicine? old]) async {
    final medicine = await showDialog<Medicine>(
      context: context,
      builder: (_) => MedicineDialog(
        existingNames: _existingNames(except: old),
        api: widget.api,
        medicine: old,
      ),
    );
    if (medicine == null) return; // Cancel

    _putInList(medicine);
    if (!medicine.isChecked) {
      _showMessage('${medicine.name} saved without checking (server offline).');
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
              setState(() => _medicines.insert(min(index, _medicines.length), medicine));
              _save();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = [..._medicines]..sort((a, b) => (a.time ?? '99').compareTo(b.time ?? '99'));
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Medicines'),
            Text(
              '${_medicines.length} medicine${_medicines.length == 1 ? '' : 's'} saved',
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
      floatingActionButton: _medicines.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _addOrEdit,
              icon: const Icon(Icons.add),
              label: const Text('Add medicine'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
              children: [
                if (_medicines.isEmpty)
                  EmptyStateCard(
                    icon: Icons.medication_outlined,
                    title: 'No medicines yet',
                    text: 'Add the medicines you take. The app checks your symptoms against them.',
                    action: FilledButton.icon(
                      onPressed: _addOrEdit,
                      icon: const Icon(Icons.add),
                      label: const Text('Add medicine'),
                    ),
                  )
                else ...[
                  _adherenceCard(context),
                  const SizedBox(height: 24),
                  Text('Today', style: text.titleMedium),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 178,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: today.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => _todayCard(today[i]),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('All medicines', style: text.titleMedium),
                  Text('Tap a medicine to see its common and rare side effects.',
                      style: text.bodySmall?.copyWith(color: AppColors.muted)),
                  const SizedBox(height: 12),
                  for (final m in _medicines) _medicineCard(m),
                ],
              ],
            ),
    );
  }

  /// Ring with the share of today's medicines marked "Taken".
  Widget _adherenceCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = _medicines.length;
    final done = _taken.length;
    final percent = total == 0 ? 0 : (done * 100 / total).round();
    return AppPanel(
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        SizedBox(
          width: 92,
          height: 92,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
              value: total == 0 ? 0 : done / total,
              strokeWidth: 9,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.raised,
              color: AppColors.teal,
            ),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$percent%', style: text.titleLarge),
                Text('taken', style: text.bodySmall?.copyWith(color: AppColors.muted)),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(formatDate(DateTime.now()),
                  style: text.bodySmall?.copyWith(color: AppColors.muted)),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.check_circle, size: 18, color: AppColors.teal),
                const SizedBox(width: 6),
                Text('$done taken', style: text.bodyMedium),
                const SizedBox(width: 14),
                const Icon(Icons.radio_button_unchecked, size: 18, color: AppColors.muted),
                const SizedBox(width: 6),
                Text('${total - done} waiting', style: text.bodyMedium),
              ]),
              const SizedBox(height: 8),
              Text(
                done == total
                    ? 'Great, all medicines taken today!'
                    : 'Tap "Taken" after each dose.',
                style: text.bodySmall
                    ?.copyWith(color: done == total ? AppColors.teal : AppColors.muted),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  /// A card in the "Today" row: name, dose, time and the "Taken" button.
  Widget _todayCard(Medicine m) {
    final text = Theme.of(context).textTheme;
    final taken = _taken.contains(m.id);
    return Container(
      width: 168,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: taken ? AppColors.teal.withValues(alpha: 0.6) : AppColors.line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const IconTile(Icons.medication, size: 36),
            const Spacer(),
            if (m.time != null)
              Text(m.time!, style: text.labelMedium?.copyWith(color: AppColors.muted)),
          ]),
          const SizedBox(height: 10),
          Text(m.name, style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(m.dose ?? 'No dose set',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: AppColors.muted)),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: taken
                ? FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => _toggleTaken(m),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Taken'),
                  )
                : OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => _toggleTaken(m),
                    child: const Text('Mark taken'),
                  ),
          ),
        ],
      ),
    );
  }

  /// One medicine: a simple row. Tap = side effects; the menu has Edit and Delete.
  Widget _medicineCard(Medicine m) {
    final text = Theme.of(context).textTheme;
    final dose = (m.dose != null && m.dose!.isNotEmpty) ? m.dose! : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => m.isChecked ? _openDetails(m) : _checkAgain(m),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
            child: Row(children: [
              IconTile(m.isChecked ? Icons.medication : Icons.cloud_off_outlined,
                  size: 48,
                  color: m.isChecked ? AppColors.teal : AppColors.rare,
                  background: m.isChecked ? AppColors.tealSoft : AppColors.rareSoft),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name, style: text.titleMedium),
                    if (dose != null)
                      Text(dose, style: text.bodySmall?.copyWith(color: AppColors.muted)),
                    if (!m.isChecked)
                      Text('Not checked yet (server offline). Tap to check.',
                          style: text.bodySmall?.copyWith(color: AppColors.rare)),
                  ],
                ),
              ),
              if (m.time != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                      color: AppColors.canvas, borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.schedule, size: 15, color: AppColors.pine),
                    const SizedBox(width: 4),
                    Text(m.time!, style: text.labelMedium),
                  ]),
                ),
              PopupMenuButton<String>(
                tooltip: 'Options',
                icon: const Icon(Icons.more_vert, color: AppColors.muted),
                onSelected: (v) {
                  if (v == 'edit') _addOrEdit(m);
                  if (v == 'delete') _deleteMedicine(m);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.edit_outlined),
                          title: Text('Edit'))),
                  PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.delete_outline),
                          title: Text('Delete'))),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Add / edit form. Returns the [Medicine] or null (Cancel).
/// Week 5: a new or changed name is checked on the backend before closing.
class MedicineDialog extends StatefulWidget {
  const MedicineDialog({
    super.key,
    required this.existingNames,
    required this.api,
    this.medicine,
  });

  /// Lower-case names already in the list, to block duplicates.
  final Set<String> existingNames;
  final ApiClient api;

  /// The medicine to edit (null = add a new one).
  final Medicine? medicine;

  @override
  State<MedicineDialog> createState() => _MedicineDialogState();
}

class _MedicineDialogState extends State<MedicineDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameCtrl = TextEditingController(text: widget.medicine?.name);
  late final _doseCtrl = TextEditingController(text: widget.medicine?.dose);
  late TimeOfDay? _time = _parseTime(widget.medicine?.time);
  late DateTime? _startDate = widget.medicine?.startDate;

  bool _checking = false; // waiting for the server
  bool _offline = false; // server not reachable -> allow "Save anyway"
  String? _serverError; // e.g. "not found in the drug database"

  bool get _editing => widget.medicine != null;

  static TimeOfDay? _parseTime(String? t) {
    if (t == null) return null;
    final parts = t.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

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

  Medicine _result(String name, {String? matchedDrug, int? count}) {
    final dose = _doseCtrl.text.trim();
    final old = widget.medicine;
    return Medicine(
      id: old?.id ?? newId(),
      name: name,
      dose: dose.isEmpty ? null : dose,
      addedAt: old?.addedAt ?? DateTime.now(),
      matchedDrug: matchedDrug,
      sideEffectCount: count,
      time: _time == null
          ? null
          : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
      startDate: _startDate,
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

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: 'When did you start taking it?',
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _submit() async {
    setState(() => _serverError = null);
    if (!_formKey.currentState!.validate()) return;
    final typed = _nameCtrl.text.trim();
    final old = widget.medicine;

    // Editing without changing the name: no need to ask the server again.
    if (old != null && typed.toLowerCase() == old.name.toLowerCase()) {
      Navigator.of(context)
          .pop(_result(old.name, matchedDrug: old.matchedDrug, count: old.sideEffectCount));
      return;
    }
    // Server was offline and the user pressed "Save anyway".
    if (_offline) {
      Navigator.of(context).pop(_result(typed));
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
        Navigator.of(context).pop(_result(name, matchedDrug: info.matchedDrug, count: info.count));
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
      title: Text(_editing ? 'Edit medicine' : 'Add medicine'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameCtrl,
                autofocus: !_editing,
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
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule, size: 18),
                label:
                    Text(_time == null ? 'Time (optional)' : 'Take at ${_time!.format(context)}'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickStartDate,
                icon: const Icon(Icons.event, size: 18),
                label: Text(_startDate == null
                    ? 'Start date (optional)'
                    : 'Started ${formatDate(_startDate!)}'),
              ),
              if (_offline) ...[
                const SizedBox(height: 16),
                Text(
                  'Cannot reach the server, so the name cannot be checked. '
                  'You can save it now and check it later.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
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
              : Text(_offline ? 'Save anyway' : (_editing ? 'Save' : 'Add')),
        ),
      ],
    );
  }
}
