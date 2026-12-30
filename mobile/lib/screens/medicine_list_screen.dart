import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../data/turkish_names.dart';
import '../logic/alert_rules.dart';
import '../models/diary_entry.dart';
import '../models/drug_info.dart';
import '../models/report.dart';
import '../services/auth_service.dart';
import '../models/medicine.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/report_widgets.dart';
import 'medicine_detail_screen.dart';
import 'pre_check_screen.dart';

/// WEEK 2 — Medicine list: add, edit and delete medicines.
/// WEEK 5 — Connected to the backend: every new medicine is checked in the
/// SIDER database (spelling is corrected), and tapping a medicine shows its
/// real known side effects.
class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({
    super.key,
    required this.api,
    this.refreshToken = 0,
    this.user,
    this.onWriteNote,
    this.onLogSymptom,
    this.onAnalyze,
    this.onSignOut,
  });

  final ApiClient api;

  /// Signed-in user (for the greeting and Demo Mode banner).
  final AppUser? user;

  /// Opens the Daily Diary (next step after adding medicines).
  final VoidCallback? onWriteNote;

  /// "Log a symptom" on a medicine screen: opens the diary for that medicine.
  final ValueChanged<String>? onLogSymptom;

  /// Opens the report of a diary entry (from the safety warning).
  final ValueChanged<DiaryEntry>? onAnalyze;

  /// Exit Demo Mode.
  final VoidCallback? onSignOut;

  /// Changes every time the tab is opened: reload.
  final int refreshToken;

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final _storage = const LocalStorage();
  List<Medicine> _medicines = [];
  List<DiaryEntry> _entries = [];
  UserProfile _profile = const UserProfile();
  Set<String> _taken = {}; // ticked "Taken" today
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
    final profile = await _storage.loadProfile();
    final taken = await _storage.loadTaken(DateTime.now());
    final entries = await _storage.loadDiaryEntries()
      ..sort((a, b) => b.start.compareTo(a.start));
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _entries = entries;
      _profile = profile;
      _taken = taken.where((id) => meds.any((m) => m.id == id)).toSet();
      _loading = false;
    });
  }

  /// One tap answers "Did I take my medicine today?". Tap again to undo.
  void _toggleTaken(Medicine m) {
    setState(() => _taken.contains(m.id) ? _taken.remove(m.id) : _taken.add(m.id));
    _storage.saveTaken(DateTime.now(), _taken);
  }

  /// Each medicine keeps the same colour (from its name), so it is easy
  /// to recognise in the list.
  static const _palette = [
    AppColors.teal,
    Color(0xFF6AA8FF),
    Color(0xFFB38CFF),
    Color(0xFFFF8FB1),
    Color(0xFF5FD4E0),
    Color(0xFFF5C451),
  ];

  static Color colorOf(Medicine m) {
    var h = 0;
    for (final c in m.name.toLowerCase().codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return _palette[h % _palette.length];
  }

  Widget _todayCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = _medicines.length;
    final done = _taken.length;
    final all = done == total;
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('Today: $done of $total taken',
                  key: const ValueKey('taken-summary'), style: text.titleSmall),
            ),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 8,
              backgroundColor: AppColors.raised,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(height: 8),
          Text(
              all
                  ? 'All medicines taken today.'
                  : 'Tap the circle next to a medicine after you take it.',
              style: text.bodySmall?.copyWith(color: all ? AppColors.teal : AppColors.muted)),
        ],
      ),
    );
  }

  /// The newest entry of the last 14 days with a symptom from the safety list.
  (DiaryEntry, String)? get _warning {
    final since = DateTime.now().subtract(const Duration(days: 14));
    for (final e in _entries.where((e) => e.start.isAfter(since))) {
      final candidates = [
        for (final t in e.symptoms) SymptomResult(text: presetLabel(t), term: t),
        if (e.text.isNotEmpty) SymptomResult(text: e.text),
      ];
      for (final s in candidates) {
        final flag = redFlagOf(s);
        if (flag != null) return (e, flag);
      }
    }
    return null;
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
      // A similar name can be another medicine: the user must decide.
      if (info.typoCorrected) {
        _showMessage('"${m.name}" was not found. Did you mean ${info.matchedDrug}? '
            'Use Edit to correct the name.');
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
      builder: (route) => MedicineDetailScreen(
        medicine: m,
        api: widget.api,
        onLogSymptom: widget.onLogSymptom == null
            ? null
            : () {
                Navigator.of(route).pop();
                widget.onLogSymptom!(m.name);
              },
      ),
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
    final warning = _warning;
    final user = widget.user;
    final notedToday = _entries.any((e) => isSameDay(e.start, DateTime.now()));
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
                if (user != null && user.isDemo) ...[
                  _demoBanner(context),
                  const SizedBox(height: 12)
                ],
                if (warning != null) ...[
                  _warningCard(context, warning.$1, warning.$2),
                  const SizedBox(height: 12),
                ],
                _preCheckCard(context),
                const SizedBox(height: 12),
                if (_medicines.isEmpty)
                  EmptyStateCard(
                    icon: Icons.medication_outlined,
                    title: 'No medicines yet',
                    text: 'Step 1: add the medicines you take. Then write how you feel in the '
                        'Daily Diary.',
                    action: FilledButton.icon(
                      onPressed: _addOrEdit,
                      icon: const Icon(Icons.add),
                      label: const Text('Add medicine'),
                    ),
                  )
                else ...[
                  if (!notedToday && widget.onWriteNote != null) ...[
                    _nextStepCard(context),
                    const SizedBox(height: 20),
                  ],
                  _todayCard(context),
                  const SizedBox(height: 20),
                  Text('Tap a medicine to see its common and rare side effects.',
                      style: text.bodySmall?.copyWith(color: AppColors.muted)),
                  const SizedBox(height: 12),
                  for (final m in _medicines) _medicineCard(m),
                ],
              ],
            ),
    );
  }

  Widget _demoBanner(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        decoration: BoxDecoration(
          color: AppColors.tealSoft,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(children: [
          const Icon(Icons.science_outlined, color: AppColors.pine, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Demo Mode (sample data)',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.pine)),
          ),
          if (widget.onSignOut != null)
            TextButton(onPressed: widget.onSignOut, child: const Text('Exit')),
        ]),
      );

  Widget _warningCard(BuildContext context, DiaryEntry entry, String flag) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.seriousSoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.serious.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          const IconTile(Icons.gpp_maybe_outlined,
              size: 40, color: Colors.white, background: AppColors.seriousStrong),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Important safety warning',
                    style:
                        Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.serious)),
                Text('"$flag" on ${friendlyDate(entry.start)}. Seek medical attention.',
                    style: Theme.of(context).textTheme.bodySmall),
                // Under the text, so a narrow phone has room for both.
                if (widget.onAnalyze != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: AppColors.serious, visualDensity: VisualDensity.compact),
                      onPressed: () => widget.onAnalyze!(entry),
                      child: const Text('View report'),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      );

  /// "Ask before you take": check a new medicine first.
  Widget _preCheckCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      key: const ValueKey('pre-check'),
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => PreCheckScreen(api: widget.api)));
          await _load(); // the profile can be changed there
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const IconTile(Icons.fact_check_outlined, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ask before you take', style: text.titleSmall),
                  Text('Check a new medicine with your medicines and allergies.',
                      style: text.bodySmall?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.teal),
          ]),
        ),
      ),
    );
  }

  /// After adding medicines: write today's note.
  Widget _nextStepCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      key: const ValueKey('next-step'),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.teal.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: widget.onWriteNote,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const IconTile(Icons.edit_note, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Next: write today's note", style: text.titleSmall),
                  Text('How do you feel? The app checks it against these medicines.',
                      style: text.bodySmall?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.teal),
          ]),
        ),
      ),
    );
  }

  /// One medicine: a simple row. Tap = side effects; the menu has Edit and Delete.
  Widget _medicineCard(Medicine m) {
    final text = Theme.of(context).textTheme;
    final dose = (m.dose != null && m.dose!.isNotEmpty) ? m.dose! : null;
    final allergy = _profile.allergyForMedicine(m);
    final color = colorOf(m);
    final taken = _taken.contains(m.id);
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
                  color: m.isChecked ? color : AppColors.rare,
                  background: m.isChecked ? color.withValues(alpha: 0.16) : AppColors.rareSoft),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name, style: text.titleMedium),
                    if (turkishNameBeside(m.name, m.matchedDrug) case final tr?)
                      Text('In Turkish: $tr',
                          style: text.bodySmall?.copyWith(color: AppColors.muted)),
                    if (dose != null)
                      Text(dose, style: text.bodySmall?.copyWith(color: AppColors.muted)),
                    if (m.time != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(children: [
                          Icon(Icons.schedule, size: 14, color: color),
                          const SizedBox(width: 4),
                          Text(m.time!, style: text.labelMedium?.copyWith(color: color)),
                        ]),
                      ),
                    if (allergy != null)
                      Text('Matches your allergy "$allergy"',
                          style: text.bodySmall?.copyWith(color: AppColors.serious)),
                    if (!m.isChecked)
                      Text('Not checked yet (server offline). Tap to check.',
                          style: text.bodySmall?.copyWith(color: AppColors.rare)),
                  ],
                ),
              ),
              IconButton(
                tooltip: taken ? 'Taken today (tap to undo)' : 'Mark as taken',
                onPressed: () => _toggleTaken(m),
                icon: Icon(taken ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 30, color: taken ? AppColors.teal : AppColors.muted),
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
  DrugInfo? _suggestion; // a similar name was found: ask "did you mean ...?"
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

  static String _capital(String s) => s[0].toUpperCase() + s.substring(1);

  Future<void> _submit() async {
    setState(() => _serverError = null);
    if (!_formKey.currentState!.validate()) return;
    final typed = _nameCtrl.text.trim();
    final old = widget.medicine;

    // "Yes, add": the user accepted the similar name.
    if (_suggestion case final info?) {
      Navigator.of(context).pop(
          _result(_capital(info.matchedDrug), matchedDrug: info.matchedDrug, count: info.count));
      return;
    }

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
        _serverError = 'Not found in the drug database. Check the spelling, or '
            'type the active ingredient on the box.';
      } else if (widget.existingNames.contains(info.matchedDrug.toLowerCase())) {
        _serverError = 'Already in your list (as ${info.matchedDrug})';
      } else if (info.typoCorrected) {
        // The server found a similar name. It can be a spelling mistake or a
        // different medicine, so it is never added without asking.
        _suggestion = info;
      } else {
        Navigator.of(context).pop(_result(typed, matchedDrug: info.matchedDrug, count: info.count));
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
                onChanged: (_) {
                  if (_suggestion != null) setState(() => _suggestion = null);
                },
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
              if (_suggestion case final info?) ...[
                const SizedBox(height: 16),
                Text(
                  '"${_nameCtrl.text.trim()}" was not found. Did you mean '
                  '${_capital(info.matchedDrug)}? Check the name on the box.',
                  style: const TextStyle(color: AppColors.rare),
                ),
              ],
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
              : Text(_suggestion != null
                  ? 'Yes, ${_editing ? 'save' : 'add'}'
                  : _offline
                      ? 'Save anyway'
                      : (_editing ? 'Save' : 'Add')),
        ),
      ],
    );
  }
}
