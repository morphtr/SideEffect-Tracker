import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/local_storage.dart';
import '../widgets/app_logo.dart';
import 'diary_screen.dart';
import 'home_screen.dart';
import 'medicine_list_screen.dart';
import 'report_screen.dart';
import 'testing_screen.dart';

/// Holds the 5 main screens.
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
  static const _home = 0, _diaryTab = 2, _report = 3;

  static const _destinations = [
    _Destination(Icons.home_outlined, Icons.home, 'Home'),
    _Destination(Icons.medication_outlined, Icons.medication, 'Medicines'),
    _Destination(Icons.edit_note_outlined, Icons.edit_note, 'Diary'),
    _Destination(Icons.assessment_outlined, Icons.assessment, 'Report'),
    _Destination(Icons.fact_check_outlined, Icons.fact_check, 'Testing'),
  ];

  int _currentIndex = _startTab();

  /// The report is only built once its tab has been opened, so the app
  /// does not ask the backend / Gemini at start-up.
  late bool _reportOpened = _currentIndex == _report;

  /// Web demo only: ".../app/?tab=diary" opens the Diary tab directly.
  /// On the phone there is no "?tab=", so the app starts on Home (0).
  static int _startTab() {
    const tabs = ['home', 'medicines', 'diary', 'report', 'testing'];
    final index = tabs.indexOf(Uri.base.queryParameters['tab'] ?? '');
    return index == -1 ? 0 : index;
  }

  final _testing = const TestingScreen();

  /// Home and Report are built again every time their tab is opened,
  /// so they always show the current medicines and notes.
  int _homeVersion = 0;
  int _reportVersion = 0;
  int _diaryVersion = 0;
  int _medicinesVersion = 0;
  String? _reportEntryId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showDisclaimer());
  }

  /// Week 7 task, done early: the first time a user signs in, they must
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
          'The side-effect data comes from SIDER 4.1 and openFDA; symptoms are '
          'found by an AI model and can be wrong. Always ask a doctor or '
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

  void _open(int index) => setState(() {
        if (index == _home && _currentIndex != _home) _homeVersion++;
        if (index == _diaryTab && _currentIndex != _diaryTab) _diaryVersion++;
        if (index == 1 && _currentIndex != 1) _medicinesVersion++;
        if (index == _report && _currentIndex != _report) {
          _reportVersion++;
          _reportEntryId = null; // opened from the menu: newest note
        }
        if (index == _report) _reportOpened = true;
        _currentIndex = index;
      });

  /// "Analyze" in the diary or on Home: open the report for that note.
  void _analyze(DiaryEntry entry) => setState(() {
        _reportEntryId = entry.id;
        _reportVersion++;
        _reportOpened = true;
        _currentIndex = _report;
      });

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        key: ValueKey('home$_homeVersion'),
        user: widget.user,
        onOpenTab: _open,
        onAnalyze: _analyze,
        onSignOut: widget.onSignOut,
      ),
      MedicineListScreen(
        key: const ValueKey('medicines'),
        api: widget.api,
        refreshToken: _medicinesVersion,
      ),
      DiaryScreen(
        key: const ValueKey('diary'),
        onAnalyze: _analyze,
        refreshToken: _diaryVersion,
      ),
      if (_reportOpened)
        ReportScreen(
          key: ValueKey('report$_reportVersion'),
          api: widget.api,
          userName: widget.user.name,
          initialEntryId: _reportEntryId,
          onAddMedicine: () => _open(1),
          onWriteNote: () => _open(2),
        )
      else
        const SizedBox.shrink(),
      _testing,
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
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040), child: body),
              ),
            ),
          ]),
        );
      }
      return Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _open,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (final d in _destinations)
              NavigationDestination(
                  icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
          ],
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

  static const _bg = Color(0xFF0F3B38);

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
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SideEffect',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              Text('TRACKER',
                  style: TextStyle(
                      color: Color(0xFF80CBC4), fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
            ]),
          ]),
          const SizedBox(height: 32),
          for (var i = 0; i < destinations.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: i == selected ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelected(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Icon(i == selected ? destinations[i].selectedIcon : destinations[i].icon,
                          color: i == selected ? const Color(0xFFA7F3D0) : Colors.white70, size: 22),
                      const SizedBox(width: 14),
                      Text(destinations[i].label,
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
            ),
          const Spacer(),
          const Text('Student 3 · Mobile app\nData: SIDER 4.1 · openFDA · Gemini',
              style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5)),
          const SizedBox(height: 10),
          const Text('Educational prototype —\nnot medical advice.',
              style: TextStyle(color: Colors.white38, fontSize: 12, height: 1.4)),
        ],
      ),
    );
  }
}
