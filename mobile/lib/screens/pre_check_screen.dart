import 'package:material_ui/material_ui.dart';

import '../data/turkish_names.dart';
import '../logic/pre_check.dart';
import '../models/drug_safety.dart';
import '../models/medicine.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import 'equivalents_screen.dart';
import 'profile_screen.dart';

/// WEEK 6: "Ask before you take". Checks a medicine the user does not take yet
/// against the saved medicines, allergies and chronic conditions
/// (POST /pre-check-drug). It never says that a medicine is safe.
class PreCheckScreen extends StatefulWidget {
  const PreCheckScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<PreCheckScreen> createState() => _PreCheckScreenState();
}

class _PreCheckScreenState extends State<PreCheckScreen> {
  static const _storage = LocalStorage();
  final _ctrl = TextEditingController();

  List<Medicine> _medicines = [];
  UserProfile _profile = const UserProfile();
  bool _loading = true;
  bool _checking = false;
  String? _error; // under the text field
  DrugCheck? _result;
  bool _alreadyTaken = false; // the typed medicine is in the user's list

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final medicines = await _storage.loadMedicines();
    final profile = await _storage.loadProfile();
    if (!mounted) return;
    setState(() {
      _medicines = medicines;
      _profile = profile;
      _loading = false;
    });
  }

  Future<void> _check() async {
    final name = _ctrl.text.trim();
    if (_checking) return;
    if (name.length < 2) {
      setState(() => _error = 'Please enter a medicine name');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _error = null;
      _result = null;
    });
    // A medicine must not be reported as a duplicate of itself.
    final own = sameMedicine(name, _medicines);
    try {
      final result = await widget.api.preCheckDrug(
        name,
        medicines: [
          for (final m in _medicines)
            if (m.id != own?.id) m.name
        ],
        allergies: _profile.allergies,
        conditions: conditionsForCheck(_profile),
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _alreadyTaken = own != null;
        if (result == null) {
          _error = 'Not found. Check the spelling, or type the active ingredient on the box.';
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = '${e.message} Nothing was checked.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _openProfile() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
    await _load();
    // The old answer was for the old profile.
    if (mounted) setState(() => _result = null);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Ask before you take')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text(
                    'Thinking about a new medicine? See if it conflicts with your medicines, '
                    'allergies or illnesses.',
                    style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 16),
                TextField(
                  controller: _ctrl,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Medicine name',
                    hintText: 'e.g. Nurofen',
                    errorText: _error,
                    errorMaxLines: 4,
                  ),
                  onChanged: (_) {
                    if (_result != null || _error != null) {
                      setState(() {
                        _result = null;
                        _error = null;
                      });
                    }
                  },
                  onSubmitted: (_) => _check(),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _checking ? null : _check,
                  icon: _checking
                      ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.fact_check_outlined),
                  label: Text(_checking ? 'Checking...' : 'Check'),
                ),
                const SizedBox(height: 20),
                if (result != null) ...[
                  if (result.corrected) ...[
                    _corrected(context, result),
                    const SizedBox(height: 12)
                  ],
                  _summary(context, result),
                  const SizedBox(height: 12),
                  for (final w in _unique(result.warnings)) _warning(context, w),
                  if (!result.labelChecked && result.risk != RiskLevel.unknown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                          'The official label could not be read, so this check is not complete.',
                          style: text.bodySmall?.copyWith(color: AppColors.rare)),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => EquivalentsScreen(name: result.name, api: widget.api))),
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Other brands'),
                  ),
                  const SizedBox(height: 20),
                ],
                _checkedAgainst(context),
                const SizedBox(height: 12),
                Text(
                    'For this check your medicines, allergies and illnesses are sent to the '
                    "app's server. Source: official US drug labels (openFDA) and a short list of "
                    'safety rules. It can miss a problem and is not medical advice.',
                    style: text.bodySmall?.copyWith(color: AppColors.muted)),
              ],
            ),
    );
  }

  /// One card per illness, also for a medicine with two ingredients and for
  /// "asthma" + "COPD" (one line in the profile). The most serious one is kept.
  static List<SafetyWarning> _unique(List<SafetyWarning> all) {
    final seen = <String>{};
    return [
      for (final w in [...all.where((w) => w.high), ...all.where((w) => !w.high)])
        if (seen.add(w.kind == WarningKind.condition
            ? '${w.kind}|${conditionName(w.subject)}'
            : '${w.kind}|${w.subject}|${w.ingredient}'))
          w,
    ];
  }

  /// A similar name was checked: say it before the answer.
  Widget _corrected(BuildContext context, DrugCheck r) {
    final text = Theme.of(context).textTheme;
    return AppPanel(
      key: const ValueKey('corrected'),
      color: AppColors.rareSoft,
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.spellcheck, size: 20, color: AppColors.rare),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
              'You typed "${r.query}". It was not found, so "${r.name}" was checked. If that is '
              'not your medicine, do not use this answer.',
              style: text.bodySmall),
        ),
      ]),
    );
  }

  Widget _summary(BuildContext context, DrugCheck r) {
    final text = Theme.of(context).textTheme;
    final (icon, color, background, title, advice) = switch (r.risk) {
      RiskLevel.high => (
          Icons.gpp_maybe_outlined,
          AppColors.serious,
          AppColors.seriousSoft,
          'Important warning',
          'Talk to your doctor or pharmacist before you take it.'
        ),
      RiskLevel.moderate => (
          Icons.warning_amber_rounded,
          AppColors.rare,
          AppColors.rareSoft,
          'Be careful',
          'Ask your doctor or pharmacist before you take it.'
        ),
      RiskLevel.low => (
          Icons.check_circle_outline,
          AppColors.common,
          AppColors.commonSoft,
          'No conflict found',
          'This does not prove that it is safe for you. Read the leaflet and ask your '
              'pharmacist if you are not sure.'
        ),
      RiskLevel.unknown => (
          Icons.help_outline,
          AppColors.unknown,
          AppColors.unknownSoft,
          'Could not be checked',
          'The official label could not be read. Ask your doctor or pharmacist before you take it.'
        ),
    };
    final ingredients = r.ingredients.join(', ');
    return Container(
      key: ValueKey('risk-${r.risk.name}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: text.titleMedium?.copyWith(color: color)),
            const SizedBox(height: 2),
            Text(
                ingredients.toLowerCase() == r.name.toLowerCase()
                    ? r.name
                    : '${r.name} ($ingredients)',
                style: text.titleSmall),
            if (r.ingredients.any((i) => turkishNameBeside(i, i) != null))
              Text('In Turkish: ${r.ingredients.map((i) => turkishName(i) ?? i).join(', ')}',
                  style: text.bodySmall?.copyWith(color: AppColors.muted)),
            const SizedBox(height: 6),
            Text(
                _alreadyTaken
                    ? 'This medicine is already in your list. Keep taking it as your doctor '
                        'said, and ask them about the points below. Do not stop it on your own.'
                    : advice,
                style: text.bodySmall),
          ]),
        ),
      ]),
    );
  }

  Widget _warning(BuildContext context, SafetyWarning w) {
    final text = Theme.of(context).textTheme;
    final color = w.high ? AppColors.serious : AppColors.rare;
    final subject = conditionName(w.subject);
    final (icon, title) = switch (w.kind) {
      WarningKind.allergy => (Icons.block, 'Your allergy: $subject'),
      WarningKind.interaction => (Icons.compare_arrows, 'With your medicine: $subject'),
      WarningKind.condition => (Icons.monitor_heart_outlined, 'Your illness: $subject'),
    };
    // Conditions are found by searching words, so say only what is certain.
    final line = w.kind == WarningKind.condition
        ? 'The official label of ${w.ingredient} mentions this in its '
            '${w.high ? 'strongest warnings' : 'warnings'}.'
        : w.message;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppPanel(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: text.titleSmall),
              const SizedBox(height: 2),
              Text(line, style: text.bodySmall),
              if (w.excerpt.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Label: "${w.excerpt}"',
                    style: text.bodySmall
                        ?.copyWith(color: AppColors.muted, fontStyle: FontStyle.italic)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _checkedAgainst(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final empty = _profile.allergies.isEmpty && _profile.conditions.isEmpty;
    Widget line(String label, Iterable<String> values) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$label: ', style: const TextStyle(color: AppColors.muted)),
              TextSpan(text: values.isEmpty ? 'none entered' : values.join(', ')),
            ]),
            style: text.bodySmall,
          ),
        );
    return AppPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Checked against', style: text.titleSmall),
        line('Medicines', _medicines.map((m) => m.name)),
        line('Allergies', _profile.allergies),
        line('Illnesses', _profile.conditions),
        if (empty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Add your allergies and illnesses, or they cannot be checked.',
                style: text.bodySmall?.copyWith(color: AppColors.rare)),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: _openProfile, child: const Text('Edit My Profile')),
        ),
      ]),
    );
  }
}
