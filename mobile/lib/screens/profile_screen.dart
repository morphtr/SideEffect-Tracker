import 'package:material_ui/material_ui.dart';

import '../models/medicine.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/local_storage.dart';
import '../theme/app_theme.dart';
import 'pre_check_screen.dart';

/// My Profile: age, gender, allergies and chronic conditions.
///
/// Saved on the phone as soon as something changes. "Check my medicines"
/// compares the allergies with the saved medicine names; the whole profile
/// is also printed on the doctor report.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.api});

  /// For the "Ask before you take" button (null = no button, when the profile
  /// was opened from that screen).
  final ApiClient? api;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _storage = LocalStorage();
  static const _genders = ['Female', 'Male'];

  UserProfile _profile = const UserProfile();
  List<Medicine> _medicines = [];
  bool _loading = true;
  bool _checked = false; // "Check my medicines" was tapped

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await _storage.loadProfile();
    final medicines = await _storage.loadMedicines();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _medicines = medicines;
      _loading = false;
    });
  }

  void _update(UserProfile p) {
    setState(() {
      _profile = p;
      _checked = false;
    });
    _storage.saveProfile(p);
  }

  Future<void> _addAllergy() async {
    final ctrl = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add allergy'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'e.g. Penicillin'),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(ctrl.text), child: const Text('Add')),
        ],
      ),
    );
    final name = value?.trim() ?? '';
    if (name.isEmpty) return;
    if (_profile.allergies.any((a) => a.toLowerCase() == name.toLowerCase())) return;
    _update(_profile.copyWith(allergies: [..._profile.allergies, name]));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                _personal(context),
                const SizedBox(height: 14),
                _allergies(context),
                const SizedBox(height: 14),
                _conditions(context),
                const SizedBox(height: 14),
                _check(context),
                if (widget.api case final api?) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => PreCheckScreen(api: api)));
                      await _load(); // the profile can be changed there
                    },
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Ask before you take'),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _header(BuildContext context, IconData icon, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.teal),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        ]),
      );

  // ---------------- Personal information ----------------

  Widget _personal(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget row(String label, Widget value) => SizedBox(
          height: 52,
          child: Row(children: [
            Text(label, style: text.bodyLarge),
            const SizedBox(width: 12),
            // The value takes the rest of the row and shortens with "..." if needed.
            Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
          ]),
        );
    return AppPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(context, Icons.badge_outlined, 'Personal information'),
          row(
            'Age',
            DropdownButton<int?>(
              key: const ValueKey('age'),
              value: _profile.age,
              hint: const Text('Select'),
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(AppRadius.control),
              menuMaxHeight: 320,
              style: text.bodyLarge?.copyWith(color: AppColors.teal),
              items: [
                for (var a = 1; a <= 110; a++) DropdownMenuItem(value: a, child: Text('$a')),
              ],
              onChanged: (a) => _update(_profile.copyWith(age: () => a)),
            ),
          ),
          const Divider(height: 1),
          row(
            'Gender',
            DropdownButton<String?>(
              key: const ValueKey('gender'),
              value: _profile.gender,
              isExpanded: true,
              alignment: AlignmentDirectional.centerEnd,
              selectedItemBuilder: (_) => [
                for (final g in [null, ..._genders])
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(g ?? 'Prefer not to say',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyLarge?.copyWith(color: AppColors.teal)),
                  ),
              ],
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(AppRadius.control),
              style: text.bodyLarge?.copyWith(color: AppColors.teal),
              items: [
                const DropdownMenuItem(value: null, child: Text('Prefer not to say')),
                for (final g in _genders) DropdownMenuItem(value: g, child: Text(g)),
              ],
              onChanged: (g) => _update(_profile.copyWith(gender: () => g)),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Allergies ----------------

  Widget _allergies(BuildContext context) => AppPanel(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(context, Icons.warning_amber_rounded, 'My allergies'),
            if (_profile.allergies.isNotEmpty)
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in _profile.allergies)
                  InputChip(
                    label: Text(a),
                    onDeleted: () =>
                        _update(_profile.copyWith(allergies: [..._profile.allergies]..remove(a))),
                    deleteButtonTooltipMessage: 'Remove $a',
                  ),
              ])
            else
              Text('No allergies added.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
            const SizedBox(height: 4),
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: _addAllergy,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Add allergy'),
            ),
          ],
        ),
      );

  // ---------------- Chronic conditions ----------------

  Widget _conditions(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget tile(String c) {
      final on = _profile.conditions.contains(c);
      return Material(
        color: on ? AppColors.tealSoft : AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.control),
          onTap: () {
            final next = {..._profile.conditions};
            on ? next.remove(c) : next.add(c);
            _update(_profile.copyWith(conditions: next));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(children: [
              Icon(on ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 20, color: on ? AppColors.teal : AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(c,
                    style: text.bodySmall?.copyWith(
                        color: on ? AppColors.ink : AppColors.muted, fontWeight: FontWeight.w500)),
              ),
            ]),
          ),
        ),
      );
    }

    const list = UserProfile.chronicConditions;
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(context, Icons.monitor_heart_outlined, 'My chronic conditions'),
          for (var i = 0; i < list.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(children: [
              Expanded(child: tile(list[i])),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < list.length ? tile(list[i + 1]) : const SizedBox()),
            ]),
          ],
        ],
      ),
    );
  }

  // ---------------- Check my medicines ----------------

  Widget _check(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(context, Icons.fact_check_outlined, 'Check my medicines'),
          Text(
            'Compares your allergies with your saved medicines. Your profile is also printed '
            'on the doctor report.',
            style: text.bodySmall?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => setState(() => _checked = true),
              icon: const Icon(Icons.health_and_safety_outlined),
              label: const Text('Check my medicines'),
            ),
          ),
          if (_checked) ...[const SizedBox(height: 14), ..._results(context)],
        ],
      ),
    );
  }

  List<Widget> _results(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (_medicines.isEmpty) {
      return [Text('Add your medicines first (My Medicines tab).', style: text.bodySmall)];
    }
    if (_profile.allergies.isEmpty) {
      return [Text('Add your allergies above, then check again.', style: text.bodySmall)];
    }
    final matches = [
      for (final m in _medicines)
        if (_profile.allergyForMedicine(m) case final allergy?) (m, allergy),
    ];
    if (matches.isEmpty) {
      return [
        Row(children: [
          const Icon(Icons.check_circle, color: AppColors.teal, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text('None of your ${_medicines.length} medicines match your allergies.',
                style: text.bodySmall),
          ),
        ]),
      ];
    }
    return [
      for (final (m, allergy) in matches)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.seriousSoft,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline, color: AppColors.serious, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${m.name} matches your allergy "$allergy". Ask your doctor or pharmacist '
                'before taking it.',
                style: text.bodySmall,
              ),
            ),
          ]),
        ),
    ];
  }
}
