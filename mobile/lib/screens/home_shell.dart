import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../widgets/app_logo.dart';
import 'diary_screen.dart';
import 'feedback_screen.dart';
import 'medicine_list_screen.dart';
import 'more_screen.dart';
import '../theme/app_theme.dart';
import 'profile_screen.dart';
import 'report_screen.dart';

/// Holds the screens of the project brief: My Medicines, Daily Diary,
/// Side Effect Report, and More (account, user testing, about).
/// Phone: bottom navigation bar. Wide screen (tablet / browser): a dark
/// side menu on the left. IndexedStack keeps each screen alive, so
/// switching tabs does not lose what the user was typing.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.api,
    required this.user,
    required this.onSignOut,
  });

  final ApiClient api;
  final AppUser user;
  final VoidCallback onSignOut;

  /// Screens wider than this get the side menu.
  static const wideLayout = 900.0;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _Destination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const _Destination(this.icon, this.selectedIcon, this.label);
}

class _HomeShellState extends State<HomeShell> {
  static const _medicinesTab = 0, _diaryTab = 1, _report = 2;

  static const _destinations = [
    _Destination(Icons.medication_outlined, Icons.medication, 'Medicines'),
    _Destination(Icons.edit_note_outlined, Icons.edit_note, 'Diary'),
    _Destination(Icons.assignment_outlined, Icons.assignment, 'Report'),
    _Destination(Icons.more_horiz, Icons.more_horiz, 'More'),
  ];

  int _currentIndex = _startTab();

  /// The report is only built once its tab has been opened, so the app
  /// does not ask the backend / Gemini at start-up.
  late bool _reportOpened = _currentIndex == _report;

  /// Web demo only: ".../app/?tab=diary" opens the Diary tab directly.
  /// On the phone there is no "?tab=", so the app starts on My Medicines (0).
  static int _startTab() {
    const tabs = {
      'medicines': 0,
      'diary': 1,
      'report': 2,
      'reports': 2,
      'more': 3,
      'profile': 3,
      'testing': 3
    };
    return tabs[Uri.base.queryParameters['tab']] ?? 0;
  }

  /// Week 4 demo in the menu: ".../app/?tab=report&example=1".
  static final _exampleOnly = Uri.base.queryParameters['example'] == '1';

  /// Home and Report are built again every time their tab is opened,
  /// so they always show the current medicines and notes.
  int _reportVersion = 0;
  int _diaryVersion = 0;
  int _medicinesVersion = 0;
  String? _diaryMedicine; // set by "Log a symptom"
  String? _reportEntryId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _showDisclaimer();
      // Web demo: ".../app/?tab=profile" opens My Profile.
      if (mounted && Uri.base.queryParameters['tab'] == 'profile') {
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => ProfileScreen(api: widget.api)));
      }
      // ".../app/?tab=testing" opens User Testing.
      if (mounted && Uri.base.queryParameters['tab'] == 'testing') _openFeedback();
    });
  }

  /// The first time a user signs in, they must
  /// confirm that this is not medical advice.
  Future<void> _showDisclaimer() async {
    const storage = LocalStorage();
    if (await storage.disclaimerAccepted() || !mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.health_and_safety_outlined, size: 36),
        title: const Text('Before you start'),
        content: const Text(
          'SideEffect Tracker is an educational prototype made by students. '
          'It is NOT medical advice and cannot diagnose anything.\n\n'
          'The side-effect data comes from SIDER 4.1, OnSIDES and openFDA; symptoms in '
          'your descriptions are read by an AI model and can be wrong. The app '
          'never tells you to stop or change a medicine: always ask a doctor or '
          'pharmacist. In an emergency call 112.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('I understand'),
          ),
        ],
      ),
    );
    await storage.acceptDisclaimer();
  }

  /// "Log a symptom" on a medicine screen: diary, linked to that medicine.
  void _logFor(String medicine) => setState(() {
        _diaryMedicine = medicine;
        _diaryVersion++;
        _currentIndex = _diaryTab;
      });

  void _open(int index) => setState(() {
        _diaryMedicine = null;
        if (index == _diaryTab && _currentIndex != _diaryTab) _diaryVersion++;
        if (index == _medicinesTab && _currentIndex != _medicinesTab) _medicinesVersion++;
        if (index == _report && _currentIndex != _report) {
          _reportVersion++;
          _reportEntryId = null; // opened from the menu: newest note
        }
        if (index == _report) _reportOpened = true;
        _currentIndex = index;
      });

  void _openFeedback() =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FeedbackScreen()));

  /// "Save and Analyze" / "View report": open the report for that entry.
  void _analyze(DiaryEntry entry) => setState(() {
        _reportEntryId = entry.id;
        _reportVersion++;
        _reportOpened = true;
        _currentIndex = _report;
      });

  @override
  Widget build(BuildContext context) {
    final screens = [
      MedicineListScreen(
        key: const ValueKey('medicines'),
        api: widget.api,
        refreshToken: _medicinesVersion,
        user: widget.user,
        onWriteNote: () => _open(_diaryTab),
        onLogSymptom: _logFor,
        onAnalyze: _analyze,
        onSignOut: widget.onSignOut,
      ),
      DiaryScreen(
        key: const ValueKey('diary'),
        onAnalyze: _analyze,
        onAddMedicine: () => _open(_medicinesTab),
        refreshToken: _diaryVersion,
        linkMedicine: _diaryMedicine,
      ),
      if (_reportOpened)
        ReportScreen(
          key: ValueKey('report$_reportVersion'),
          api: widget.api,
          userName: widget.user.name,
          initialEntryId: _reportEntryId,
          onAddMedicine: () => _open(_medicinesTab),
          onWriteNote: () => _open(_diaryTab),
          exampleOnly: _exampleOnly,
        )
      else
        const SizedBox.shrink(),
      MoreScreen(
          api: widget.api,
          user: widget.user,
          onOpenFeedback: _openFeedback,
          onSignOut: widget.onSignOut),
    ];
    final body = IndexedStack(index: _currentIndex, children: screens);

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= HomeShell.wideLayout) {
        return Scaffold(
          body: Row(children: [
            _SideMenu(
              destinations: _destinations,
              selected: _currentIndex,
              onSelected: _open,
            ),
            // Content in a centred column, like a web page.
            Expanded(
              child: Center(
                child:
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1040), child: body),
              ),
            ),
          ]),
        );
      }
      return Scaffold(
        body: body,
        // Floating capsule bar at the bottom.
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.raised,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: const Color(0xFF333333)),
              boxShadow: const [
                BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 6)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              // Inner padding keeps the outer labels away from the round corners.
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: MediaQuery(
                  // The bar has a fixed height: very large system fonts would not fit.
                  data: MediaQuery.of(context).copyWith(
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15)),
                  child: NavigationBar(
                    selectedIndex: _currentIndex,
                    onDestinationSelected: _open,
                    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                    destinations: [
                      for (final d in _destinations)
                        NavigationDestination(
                            icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Dark side menu for wide screens.
class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.destinations, required this.selected, required this.onSelected});

  final List<_Destination> destinations;
  final int selected;
  final ValueChanged<int> onSelected;

  static const _bg = Color(0xFF181818); // a little lighter than the page

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      color: _bg,
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            AppLogo(size: 40),
            SizedBox(width: 12),
            Expanded(
              child: Text('SideEffect Tracker',
                  style: TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600, height: 1.2)),
            ),
          ]),
          const SizedBox(height: 32),
          for (var i = 0; i < destinations.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: i == selected ? const Color(0xFF1F3327) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelected(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Icon(i == selected ? destinations[i].selectedIcon : destinations[i].icon,
                          color: i == selected ? const Color(0xFF5CC98D) : Colors.white70,
                          size: 22),
                      const SizedBox(width: 14),
                      Text(destinations[i].label,
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400)),
                    ]),
                  ),
                ),
              ),
            ),
          const Spacer(),
          const Text('Not medical advice.', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }
}
