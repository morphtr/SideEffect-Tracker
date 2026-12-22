import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import '../widgets/report_widgets.dart';

/// WEEK 3 — Symptom diary: record how you feel, list earlier entries.
/// WEEK 6 — Symptom buttons, severity 1-10, related medicine, start date and
/// time, optional description. "Save and Analyze" opens the report, where
/// the entry is checked by the backend (and Gemini for the description).
class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key, this.onAnalyze, this.onAddMedicine, this.refreshToken = 0});

  /// Opens the report for an entry.
  final ValueChanged<DiaryEntry>? onAnalyze;

  /// Opens My Medicines (shown when no medicine has been added yet).
  final VoidCallback? onAddMedicine;

  /// Changes every time the tab is opened: reload the medicine list
  /// without losing what is being entered.
  final int refreshToken;

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final _storage = const LocalStorage();
  final _textCtrl = TextEditingController();

  List<DiaryEntry> _entries = [];
  List<Medicine> _medicines = [];
  bool _loading = true;

  // The form.
  final _selected = <String>{}; // SIDER terms of the chosen buttons
  double _intensity = 3;
  String? _medicine;
  late DateTime _start = _nowRounded();

  static DateTime _nowRounded() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, n.hour, n.minute);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DiaryScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _loadMedicines();
  }

  Future<void> _loadMedicines() async {
    final meds = await _storage.loadMedicines();
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      if (_medicine != null && !meds.any((m) => m.name == _medicine)) _medicine = null;
    });
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final entries = await _storage.loadDiaryEntries();
    final meds = await _storage.loadMedicines();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _medicines = meds;
      _sortEntries();
      _loading = false;
    });
  }

  /// Newest first (by when the symptom started).
  void _sortEntries() => _entries.sort((a, b) {
        final byStart = b.start.compareTo(a.start);
        return byStart != 0 ? byStart : b.createdAt.compareTo(a.createdAt);
      });

  bool get _canSave => _selected.isNotEmpty || _textCtrl.text.trim().isNotEmpty;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      helpText: 'When did it start?',
    );
    if (picked != null) {
      setState(() => _start =
          DateTime(picked.year, picked.month, picked.day, _start.hour, _start.minute));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
      helpText: 'What time did it start?',
    );
    if (picked != null) {
      setState(() =>
          _start = DateTime(_start.year, _start.month, _start.day, picked.hour, picked.minute));
    }
  }

  Future<void> _saveAndAnalyze() async {
    if (!_canSave) return;
    final allPresets = [...symptomPresets, ...warningPresets].map((p) => p.$2).toList();
    final entry = DiaryEntry(
      id: newId(),
      text: _textCtrl.text.trim(),
      date: DateUtils.dateOnly(_start),
      startedAt: _start,
      createdAt: DateTime.now(),
      // keep the order of the buttons
      symptoms: allPresets.where(_selected.contains).toList(),
      intensity: _intensity.round(),
      medicine: _medicine,
    );

    setState(() {
      _entries.add(entry);
      _sortEntries();
      _selected.clear();
      _textCtrl.clear();
      _intensity = 3;
      _medicine = null;
      _start = _nowRounded();
    });
    FocusScope.of(context).unfocus(); // close keyboard
    await _storage.saveDiaryEntries(_entries);
    if (!mounted) return;

    if (widget.onAnalyze != null) {
      widget.onAnalyze!(entry);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Symptom saved')));
    }
  }

  void _deleteEntry(DiaryEntry entry) {
    final index = _entries.indexWhere((e) => e.id == entry.id);
    if (index == -1) return;
    setState(() => _entries.removeAt(index));
    _storage.saveDiaryEntries(_entries);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Entry deleted'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () {
              setState(() {
                _entries.insert(min(index, _entries.length), entry);
                _sortEntries();
              });
              _storage.saveDiaryEntries(_entries);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Symptom Diary')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                _buildForm(context),
                const SizedBox(height: 24),
                Text('Previous symptoms (${_entries.length})',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (_entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text('Nothing recorded yet. Choose how you feel above and '
                          'press "Save and Analyze".',
                          textAlign: TextAlign.center),
                    ),
                  )
                else
                  ..._entries.map(_buildEntryCard),
              ],
            ),
    );
  }

  Widget _step(String number, String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Row(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: Theme.of(context).colorScheme.primary,
            child: Text(number,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: Text(title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _chip(String label, String term, {bool warning = false}) {
    final selected = _selected.contains(term);
    const red = Color(0xFFB3261E);
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: true,
      selectedColor: warning ? const Color(0xFFFDECEC) : null,
      checkmarkColor: warning ? red : null,
      labelStyle: warning ? const TextStyle(color: red, fontWeight: FontWeight.w600) : null,
      side: warning ? const BorderSide(color: Color(0xFFF2B8B5)) : null,
      onSelected: (v) => setState(() => v ? _selected.add(term) : _selected.remove(term)),
    );
  }

  Widget _buildForm(BuildContext context) {
    final value = _intensity.round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _step('1', 'What do you feel?'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (label, term) in symptomPresets) _chip(label, term),
            ]),
            const SizedBox(height: 12),
            Text('Warning signs', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (label, term) in warningPresets) _chip(label, term, warning: true),
            ]),
            _step('2', 'How strong is it?'),
            Row(children: [
              const Text('Mild'),
              Expanded(
                child: Slider(
                  value: _intensity,
                  min: 1,
                  max: 10,
                  divisions: 9,
                  label: '$value',
                  activeColor: intensityColor(value),
                  onChanged: (v) => setState(() => _intensity = v),
                ),
              ),
              const Text('Strong'),
              const SizedBox(width: 10),
              IntensityBadge(value: value),
            ]),
            _step('3', 'Which medicine might be related? (optional)'),
            if (_medicines.isEmpty)
              Row(children: [
                const Expanded(child: Text('No medicines added yet.')),
                if (widget.onAddMedicine != null)
                  TextButton(onPressed: widget.onAddMedicine, child: const Text('Add medicine')),
              ])
            else
              DropdownButtonFormField<String?>(
                key: ValueKey('med${_medicines.length}$_medicine'),
                initialValue: _medicine,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Medicine'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Not sure')),
                  for (final m in _medicines)
                    DropdownMenuItem<String?>(value: m.name, child: Text(m.name)),
                ],
                onChanged: (v) => setState(() => _medicine = v),
              ),
            _step('4', 'When did it start?'),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(friendlyDate(_start)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text(formatTime(_start)),
                ),
              ),
            ]),
            _step('5', 'Anything else? (optional)'),
            TextField(
              controller: _textCtrl,
              minLines: 2,
              maxLines: 5,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Describe it in your own words, e.g. "after lunch my stomach hurt"',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              onPressed: _canSave ? _saveAndAnalyze : null,
              icon: const Icon(Icons.analytics_outlined),
              label: const Text('Save and Analyze'),
            ),
            if (!_canSave)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Choose at least one symptom or write a description.',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntryCard(DiaryEntry entry) {
    final scheme = Theme.of(context).colorScheme;
    final title = entry.symptoms.isNotEmpty
        ? entry.symptoms.map(presetLabel).join(', ')
        : entry.text;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.startedAt == null
                            ? friendlyDate(entry.date)
                            : '${friendlyDate(entry.start)}, ${formatTime(entry.start)}',
                        style: TextStyle(
                            color: scheme.primary, fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(title,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteEntry(entry),
                ),
              ],
            ),
            if (entry.symptoms.isNotEmpty && entry.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 12),
                child: Text(entry.text),
              ),
            const SizedBox(height: 6),
            Row(children: [
              if (entry.intensity != null) IntensityBadge(value: entry.intensity!),
              if (entry.medicine != null) ...[
                const SizedBox(width: 8),
                Icon(Icons.medication_outlined, size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: 2),
                Flexible(child: Text(entry.medicine!, overflow: TextOverflow.ellipsis)),
              ],
              const Spacer(),
              if (widget.onAnalyze != null)
                TextButton.icon(
                  onPressed: () => widget.onAnalyze!(entry),
                  icon: const Icon(Icons.analytics_outlined, size: 18),
                  label: const Text('View report'),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
