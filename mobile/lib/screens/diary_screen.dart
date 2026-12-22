import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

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
  const DiaryScreen(
      {super.key, this.onAnalyze, this.onAddMedicine, this.refreshToken = 0, this.linkMedicine});

  /// Opened from a medicine ("Log a symptom"): link the entry to it.
  final String? linkMedicine;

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

  // Voice input (speech to text): the phone's / browser's own recogniser.
  final _speech = SpeechToText();
  bool _speechReady = false;
  bool _listening = false;
  String _textBeforeVoice = '';

  List<DiaryEntry> _entries = [];
  List<Medicine> _medicines = [];
  bool _loading = true;

  // The form.
  final _selected = <String>{}; // SIDER terms of the chosen buttons
  double _intensity = 3;
  String? _medicine;
  late DateTime _start = _nowRounded();
  bool _showMore = false; // all symptom buttons, not only the most common
  bool _showDetails = false; // medicine, start time and description

  /// The buttons shown first: the most common complaints.
  static const _quickTerms = {
    'Headache',
    'Dizziness',
    'Nausea',
    'Abdominal pain',
    'Diarrhoea',
    'Fatigue',
    'Rash',
    'Pruritus',
  };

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
    if (old.refreshToken != widget.refreshToken) _loadMedicines(link: widget.linkMedicine);
  }

  Future<void> _loadMedicines({String? link}) async {
    final meds = await _storage.loadMedicines();
    if (!mounted) return;
    setState(() {
      _medicines = meds;
      if (link != null && meds.any((m) => m.name == link)) {
        _medicine = link;
        _showDetails = true;
      }
      if (_medicine != null && !meds.any((m) => m.name == _medicine)) _medicine = null;
    });
  }

  @override
  void dispose() {
    if (_listening) _speech.stop();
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
      _showDetails = false;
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
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Daily Diary')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                Text('Write how you feel. The app checks it against your medicines.',
                    style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 16),
                ..._buildForm(context),
                const SizedBox(height: 36),
                Text('Previous symptoms (${_entries.length})', style: text.titleLarge),
                const SizedBox(height: 12),
                if (_entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text('Nothing recorded yet.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                  )
                else
                  for (var i = 0; i < _entries.length; i++)
                    _buildEntryCard(_entries[i], last: i == _entries.length - 1),
              ],
            ),
    );
  }

  Widget _label(String title, {String? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          if (trailing != null)
            Text(trailing,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        ]),
      );

  Widget _chip(String label, String term, {bool warning = false}) {
    final selected = _selected.contains(term);
    final color = warning ? AppColors.serious : AppColors.pine;
    return FilterChip(
      label: Text(label),
      selected: selected,
      selectedColor: warning ? AppColors.seriousSoft : AppColors.tealSoft,
      avatar: selected ? Icon(Icons.check, size: 18, color: color) : null,
      labelStyle: TextStyle(
        color: warning ? AppColors.serious : AppColors.ink,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected ? color : (warning ? const Color(0xFF5A2E2A) : AppColors.line),
        width: 1.5,
      ),
      onSelected: (v) => _toggleSymptom(term, v),
    );
  }

  /// A symptom button also writes its sentence into the note ("I feel
  /// dizzy."), so the user does not have to type. Tapping it again takes
  /// the sentence out.
  void _toggleSymptom(String term, bool on) {
    final phrase = presetPhrases[term];
    setState(() {
      on ? _selected.add(term) : _selected.remove(term);
      if (phrase == null) return;
      var note = _textCtrl.text;
      if (on && !note.contains(phrase)) {
        note = note.trim().isEmpty ? phrase : '${note.trimRight()} $phrase';
      } else if (!on) {
        note = note.replaceFirst(phrase, '').replaceAll(RegExp(r'  +'), ' ').trim();
      }
      _textCtrl.value =
          TextEditingValue(text: note, selection: TextSelection.collapsed(offset: note.length));
    });
  }

  /// Microphone button: speak the note instead of typing it.
  Future<void> _toggleVoice() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    if (!_speechReady) {
      try {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (mounted && (status == 'done' || status == 'notListening')) {
              setState(() => _listening = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _listening = false);
          },
        );
      } catch (_) {
        _speechReady = false;
      }
    }
    if (!mounted) return;
    if (!_speechReady) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Voice input is not available here. Try Chrome or the phone app.')));
      return;
    }
    _textBeforeVoice = _textCtrl.text.trimRight();
    setState(() => _listening = true);
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'en_US', pauseFor: const Duration(seconds: 4)),
      onResult: (result) {
        if (!mounted) return;
        final words = result.recognizedWords;
        final note = _textBeforeVoice.isEmpty ? words : '$_textBeforeVoice $words';
        setState(() => _textCtrl.value =
            TextEditingValue(text: note, selection: TextSelection.collapsed(offset: note.length)));
      },
    );
  }

  static String _strengthWord(int v) => v <= 3
      ? 'Mild'
      : v <= 6
          ? 'Moderate'
          : v <= 8
              ? 'Strong'
              : 'Very strong';

  /// 1-10 like a pain scale in a clinic: ten numbers, one tap.
  Widget _severityScale() {
    final value = _intensity.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          for (var n = 1; n <= 10; n++) ...[
            if (n > 1) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                button: true,
                selected: n == value,
                label: 'Severity $n of 10',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _intensity = n.toDouble()),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: n == value ? intensityColor(n) : AppColors.raised,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('$n',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: n == value ? AppColors.onTeal : AppColors.ink)),
                  ),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 10),
        Text.rich(TextSpan(children: [
          TextSpan(
              text: '$value/10',
              style: TextStyle(fontWeight: FontWeight.w700, color: intensityColor(value))),
          TextSpan(
              text: '  ${_strengthWord(value)}', style: const TextStyle(color: AppColors.muted)),
        ])),
      ],
    );
  }

  List<Widget> _buildForm(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final visible = _showMore
        ? symptomPresets
        : symptomPresets.where((p) => _quickTerms.contains(p.$2) || _selected.contains(p.$2));
    return [
      AppPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _label('How do you feel today?'),
            Text('Tap to add to your note',
                style: text.bodySmall?.copyWith(color: AppColors.muted)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (label, term) in visible) _chip(label, term),
            ]),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                onPressed: () => setState(() => _showMore = !_showMore),
                icon: Icon(_showMore ? Icons.expand_less : Icons.expand_more),
                label: Text(_showMore ? 'Fewer symptoms' : 'More symptoms'),
              ),
            ),
            const SizedBox(height: 8),
            Text('Warning signs', style: text.titleSmall?.copyWith(color: AppColors.serious)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (label, term) in warningPresets) _chip(label, term, warning: true),
            ]),
            const SizedBox(height: 18),
            Text('Your note', style: text.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _textCtrl,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Write or speak, e.g. "I feel dizzy and my stomach hurts"',
                suffixIcon: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    tooltip: _listening ? 'Stop voice input' : 'Speak your note',
                    onPressed: _toggleVoice,
                    style: IconButton.styleFrom(
                      backgroundColor: _listening ? AppColors.seriousStrong : AppColors.tealSoft,
                    ),
                    icon: Icon(_listening ? Icons.stop : Icons.mic,
                        color: _listening ? Colors.white : AppColors.teal),
                  ),
                ),
              ),
            ),
            if (_listening)
              Text('Listening... speak in English.',
                  style: text.bodySmall?.copyWith(color: AppColors.serious)),
            const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider()),
            _label('How strong is it?'),
            _severityScale(),
          ],
        ),
      ),
      const SizedBox(height: 12),
      AppPanel(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => setState(() => _showDetails = !_showDetails),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add details', style: text.titleMedium),
                        Text(_detailsSummary(),
                            style: text.bodySmall?.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Icon(_showDetails ? Icons.expand_less : Icons.expand_more,
                      color: AppColors.muted),
                ]),
              ),
            ),
            if (_showDetails)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_medicines.isEmpty)
                      Row(children: [
                        Expanded(
                            child: Text('No medicines added yet.',
                                style: text.bodyMedium?.copyWith(color: AppColors.muted))),
                        if (widget.onAddMedicine != null)
                          TextButton(
                              onPressed: widget.onAddMedicine, child: const Text('Add medicine')),
                      ])
                    else
                      DropdownButtonFormField<String?>(
                        key: ValueKey('med${_medicines.length}$_medicine'),
                        initialValue: _medicine,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Related medicine'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Not sure')),
                          for (final m in _medicines)
                            DropdownMenuItem<String?>(value: m.name, child: Text(m.name)),
                        ],
                        onChanged: (v) => setState(() => _medicine = v),
                      ),
                    const SizedBox(height: 12),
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
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(58),
          textStyle:
              const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w600),
        ),
        onPressed: _canSave ? _saveAndAnalyze : null,
        icon: const Icon(Icons.analytics_outlined),
        label: const Text('Save and Analyze'),
      ),
      if (!_canSave)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Write a note or choose at least one symptom.',
              textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: AppColors.muted)),
        ),
    ];
  }

  /// One line under "Add details": what is set now.
  String _detailsSummary() {
    final when =
        isSameDay(_start, DateTime.now()) ? 'Today, ${formatTime(_start)}' : friendlyDate(_start);
    final parts = [
      _medicine ?? 'Related medicine and start time',
      if (_medicine != null) when,
    ];
    return parts.join(', ');
  }

  /// One entry on the history timeline: coloured severity dot, line to the next.
  Widget _buildEntryCard(DiaryEntry entry, {bool last = false}) {
    final text = Theme.of(context).textTheme;
    final title =
        entry.symptoms.isNotEmpty ? entry.symptoms.map(presetLabel).join(', ') : entry.text;
    final color = entry.intensity == null ? AppColors.muted : intensityColor(entry.intensity!);
    final meta = [
      entry.startedAt == null
          ? friendlyDate(entry.date)
          : '${friendlyDate(entry.start)}, ${formatTime(entry.start)}',
      if (entry.medicine != null) entry.medicine!,
    ].join('  |  ');
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(children: [
              const SizedBox(height: 22),
              Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              if (!last) Expanded(child: Container(width: 2, color: AppColors.line)),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: widget.onAnalyze == null ? null : () => widget.onAnalyze!(entry),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: text.titleSmall),
                            const SizedBox(height: 2),
                            Text(meta,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(color: AppColors.muted)),
                          ],
                        ),
                      ),
                      if (entry.intensity != null) IntensityBadge(value: entry.intensity!),
                      PopupMenuButton<String>(
                        tooltip: 'Options',
                        icon: const Icon(Icons.more_vert, color: AppColors.muted),
                        onSelected: (v) {
                          if (v == 'report') widget.onAnalyze?.call(entry);
                          if (v == 'delete') _deleteEntry(entry);
                        },
                        itemBuilder: (context) => [
                          if (widget.onAnalyze != null)
                            const PopupMenuItem(value: 'report', child: Text('View report')),
                          const PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
