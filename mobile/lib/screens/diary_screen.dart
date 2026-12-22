import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/symptom_presets.dart';
import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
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
      setState(() =>
          _start = DateTime(picked.year, picked.month, picked.day, _start.hour, _start.minute));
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
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                ..._buildForm(context),
                const SizedBox(height: 32),
                Text('Previous symptoms (${_entries.length})',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (_entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text('Nothing recorded yet.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: AppColors.muted)),
                  )
                else
                  ..._entries.map(_buildEntryCard),
              ],
            ),
    );
  }

  /// One question of the form, on its own white panel.
  Widget _question(String number, String title, List<Widget> children, {String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration:
                      const BoxDecoration(color: AppColors.tealSoft, shape: BoxShape.circle),
                  child: Text(number,
                      style: const TextStyle(
                          color: AppColors.pine, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                if (hint != null)
                  Text(hint,
                      style:
                          Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
              ]),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      );

  Widget _chip(String label, String term, {bool warning = false}) {
    final selected = _selected.contains(term);
    final color = warning ? AppColors.serious : AppColors.pine;
    return FilterChip(
      label: Text(label),
      selected: selected,
      selectedColor: warning ? AppColors.seriousSoft : AppColors.tealSoft,
      labelStyle: TextStyle(
        color: warning ? AppColors.serious : AppColors.ink,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected ? color : (warning ? const Color(0xFFF1C9C6) : AppColors.line),
        width: 1.5,
      ),
      onSelected: (v) => setState(() => v ? _selected.add(term) : _selected.remove(term)),
    );
  }

  static String _strengthWord(int v) => v <= 3
      ? 'Mild'
      : v <= 6
          ? 'Moderate'
          : v <= 8
              ? 'Strong'
              : 'Very strong';

  List<Widget> _buildForm(BuildContext context) {
    final value = _intensity.round();
    final text = Theme.of(context).textTheme;
    return [
      _question('1', 'What do you feel?', [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (label, term) in symptomPresets) _chip(label, term),
        ]),
        const SizedBox(height: 20),
        Row(children: [
          const Icon(Icons.gpp_maybe_outlined, size: 18, color: AppColors.serious),
          const SizedBox(width: 6),
          Text('Warning signs', style: text.titleSmall?.copyWith(color: AppColors.serious)),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (label, term) in warningPresets) _chip(label, term, warning: true),
        ]),
      ]),
      _question('2', 'How strong is it?', [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: '$value',
                  style: TextStyle(
                      fontSize: 40,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: intensityColor(value))),
              const TextSpan(
                  text: '/10',
                  style:
                      TextStyle(fontSize: 17, color: AppColors.muted, fontWeight: FontWeight.w500)),
            ])),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(_strengthWord(value),
                  style: text.titleMedium?.copyWith(color: intensityColor(value))),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: intensityColor(value),
            thumbColor: intensityColor(value),
            inactiveTrackColor: AppColors.canvas,
            tickMarkShape: SliderTickMarkShape.noTickMark,
          ),
          child: Slider(
            value: _intensity,
            min: 1,
            max: 10,
            divisions: 9,
            label: '$value',
            onChanged: (v) => setState(() => _intensity = v),
          ),
        ),
        Row(children: [
          Text('1', style: text.bodySmall?.copyWith(color: AppColors.muted)),
          const Spacer(),
          Text('10', style: text.bodySmall?.copyWith(color: AppColors.muted)),
        ]),
      ]),
      _question(
        '3',
        'Which medicine might be related?',
        hint: 'Optional',
        [
          if (_medicines.isEmpty)
            Row(children: [
              Expanded(
                  child: Text('No medicines added yet.',
                      style: text.bodyMedium?.copyWith(color: AppColors.muted))),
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
        ],
      ),
      _question('4', 'When did it start?', [
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(friendlyDate(_start), overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule, size: 18),
              label: Text(formatTime(_start)),
            ),
          ),
        ]),
      ]),
      _question(
        '5',
        'Anything else?',
        hint: 'Optional',
        [
          TextField(
            controller: _textCtrl,
            minLines: 3,
            maxLines: 5,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'In your own words, e.g. "after lunch my stomach hurt"',
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(58),
          textStyle:
              const TextStyle(fontFamily: 'Lexend', fontSize: 17, fontWeight: FontWeight.w600),
        ),
        onPressed: _canSave ? _saveAndAnalyze : null,
        icon: const Icon(Icons.analytics_outlined),
        label: const Text('Save and Analyze'),
      ),
      if (!_canSave)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Choose at least one symptom or write a description.',
              textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: AppColors.muted)),
        ),
    ];
  }

  Widget _buildEntryCard(DiaryEntry entry) {
    final text = Theme.of(context).textTheme;
    final title =
        entry.symptoms.isNotEmpty ? entry.symptoms.map(presetLabel).join(', ') : entry.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppPanel(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 10),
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
                        style: text.bodySmall?.copyWith(color: AppColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(title, style: text.titleMedium),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline, color: AppColors.muted),
                  onPressed: () => _deleteEntry(entry),
                ),
              ],
            ),
            if (entry.symptoms.isNotEmpty && entry.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 12),
                child: Text('"${entry.text}"',
                    style: text.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
              ),
            const SizedBox(height: 8),
            Row(children: [
              if (entry.intensity != null) IntensityBadge(value: entry.intensity!),
              if (entry.medicine != null) ...[
                const SizedBox(width: 10),
                const Icon(Icons.medication_outlined, size: 16, color: AppColors.muted),
                const SizedBox(width: 4),
                Flexible(
                    child: Text(entry.medicine!,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: AppColors.muted))),
              ],
              const Spacer(),
              if (widget.onAnalyze != null)
                TextButton(
                  onPressed: () => widget.onAnalyze!(entry),
                  child: const Text('View report'),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
