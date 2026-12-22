import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../services/local_storage.dart';
import '../utils/date_format.dart';
import '../widgets/body_map.dart';

/// WEEK 3 — Diary screen: write a note, save it with the date,
/// list past notes (stored on the phone for now).
/// WEEK 6 — "Analyze" sends a note to the report screen, where it is
/// checked by Gemini + the backend (see logic/note_analyzer.dart).
class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key, this.onAnalyze, this.refreshToken = 0});

  /// Opens the report for a note (null = no Analyze button).
  final ValueChanged<DiaryEntry>? onAnalyze;

  /// Changes every time the tab is opened: reload the medicine list
  /// (for the "medicine" drop-down) without losing what is typed.
  final int refreshToken;

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final _storage = const LocalStorage();
  final _noteCtrl = TextEditingController();

  List<DiaryEntry> _entries = [];
  List<Medicine> _medicines = [];
  bool _loading = true;
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());

  // Week 6: optional details of the note.
  String? _area;
  double _intensity = 3;
  String? _medicine;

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
      if (!meds.any((m) => m.name == _medicine)) _medicine = null;
    });
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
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

  /// Newest day first; inside the same day, newest note first.
  void _sortEntries() {
    _entries.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(today.year - 2),
      lastDate: today, // no notes for future days
      helpText: 'Which day is this note about?',
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _saveNote() async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty) return;

    final entry = DiaryEntry(
      id: newId(),
      text: text,
      date: _selectedDate,
      createdAt: DateTime.now(),
      intensity: _intensity.round(),
      bodyArea: _area,
      medicine: _medicine,
    );

    setState(() {
      _entries.add(entry);
      _sortEntries();
      _noteCtrl.clear();
      _selectedDate = DateUtils.dateOnly(DateTime.now());
      _area = null;
      _intensity = 3;
      _medicine = null;
    });
    FocusScope.of(context).unfocus(); // close keyboard
    await _storage.saveDiaryEntries(_entries);

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Note saved'),
        action: widget.onAnalyze == null
            ? null
            : SnackBarAction(label: 'ANALYZE', onPressed: () => widget.onAnalyze!(entry)),
      ));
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
          content: const Text('Note deleted'),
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _buildComposer(context),
                const SizedBox(height: 24),
                Text(
                  'Past notes (${_entries.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (_entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text('No notes yet. Write how you feel today.'),
                    ),
                  )
                else
                  ..._entries.map(_buildEntryCard),
              ],
            ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Log a symptom', style: Theme.of(context).textTheme.titleMedium),
            Text('Describe how you feel in your own words; Analyze finds the symptoms.',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'e.g. I feel dizzy and my stomach hurts',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            LayoutBuilder(builder: (context, c) {
              final details = _buildDetails(context);
              final map = BodyMap(selected: _area, onChanged: (a) => setState(() => _area = a));
              return c.maxWidth >= 560
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      map,
                      const SizedBox(width: 20),
                      Expanded(child: details),
                    ])
                  : Column(children: [map, const SizedBox(height: 12), details]);
            }),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(friendlyDate(_selectedDate)),
                ),
                const Spacer(),
                // Save button is enabled only when there is some text.
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _noteCtrl,
                  builder: (context, value, _) => FilledButton.icon(
                    onPressed:
                        value.text.trim().isEmpty ? null : _saveNote,
                    icon: const Icon(Icons.save),
                    label: const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Intensity slider + medicine drop-down (Week 6, optional).
  Widget _buildDetails(BuildContext context) {
    final value = _intensity.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Text('Intensity', style: Theme.of(context).textTheme.labelLarge),
          const Spacer(),
          IntensityBadge(value: value),
        ]),
        Slider(
          value: _intensity,
          min: 1,
          max: 10,
          divisions: 9,
          label: '$value',
          activeColor: intensityColor(value),
          onChanged: (v) => setState(() => _intensity = v),
        ),
        Text('1 = very mild, 10 = very strong', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          key: ValueKey('med${_medicines.length}$_medicine'),
          initialValue: _medicine,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Medicine it may be about (optional)'),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('None selected')),
            for (final m in _medicines)
              DropdownMenuItem<String?>(value: m.name, child: Text(m.name)),
          ],
          onChanged: (v) => setState(() => _medicine = v),
        ),
      ],
    );
  }

  Widget _buildEntryCard(DiaryEntry entry) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(Icons.delete_outline),
      ),
      onDismissed: (_) => _deleteEntry(entry),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${friendlyDate(entry.date)}  ·  written ${formatTime(entry.createdAt)}',
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: scheme.primary),
                    ),
                    const SizedBox(height: 6),
                    Text(entry.text),
                    if (entry.intensity != null ||
                        entry.bodyArea != null ||
                        entry.medicine != null) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 4, children: [
                        if (entry.intensity != null) IntensityBadge(value: entry.intensity!),
                        if (entry.bodyArea != null) _tag(context, Icons.accessibility_new, entry.bodyArea!),
                        if (entry.medicine != null) _tag(context, Icons.medication_outlined, entry.medicine!),
                      ]),
                    ],
                    if (widget.onAnalyze != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                              padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                          onPressed: () => widget.onAnalyze!(entry),
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: const Text('Analyze'),
                        ),
                      ),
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
        ),
      ),
    );
  }

  Widget _tag(BuildContext context, IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12)),
        ]),
      );
}
