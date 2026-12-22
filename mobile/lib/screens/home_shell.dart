import 'package:material_ui/material_ui.dart';

import '../models/diary_entry.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import 'diary_screen.dart';
import 'home_screen.dart';
import 'medicine_list_screen.dart';
import 'report_screen.dart';

/// Holds the 4 main screens and the bottom navigation bar.
/// IndexedStack keeps each screen alive, so switching tabs
/// does not lose what the user was typing.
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

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _home = 0, _report = 3;

  int _currentIndex = _startTab();

  /// The report is only built once its tab has been opened, so the app
  /// does not ask the backend / Gemini at start-up.
  late bool _reportOpened = _currentIndex == _report;

  /// Web demo only: ".../app/?tab=diary" opens the Diary tab directly.
  /// On the phone there is no "?tab=", so the app starts on Home (0).
  static int _startTab() {
    const tabs = ['home', 'medicines', 'diary', 'report'];
    final index = tabs.indexOf(Uri.base.queryParameters['tab'] ?? '');
    return index == -1 ? 0 : index;
  }

  late final _medicines = MedicineListScreen(api: widget.api);
  late final _diary = DiaryScreen(onAnalyze: _analyze);

  /// Home and Report are built again every time their tab is opened,
  /// so they always show the current medicines and notes.
  int _homeVersion = 0;
  int _reportVersion = 0;
  String? _reportEntryId;

  void _open(int index) => setState(() {
        if (index == _home && _currentIndex != _home) _homeVersion++;
        if (index == _report && _currentIndex != _report) {
          _reportVersion++;
          _reportEntryId = null; // opened from the tab bar: newest note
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
      _medicines,
      _diary,
      if (_reportOpened)
        ReportScreen(
          key: ValueKey('report$_reportVersion'),
          api: widget.api,
          initialEntryId: _reportEntryId,
          onAddMedicine: () => _open(1),
          onWriteNote: () => _open(2),
        )
      else
        const SizedBox.shrink(),
    ];
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _open,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication),
            label: 'Medicines',
          ),
          NavigationDestination(
            icon: Icon(Icons.edit_note_outlined),
            selectedIcon: Icon(Icons.edit_note),
            label: 'Diary',
          ),
          NavigationDestination(
            icon: Icon(Icons.assessment_outlined),
            selectedIcon: Icon(Icons.assessment),
            label: 'Report',
          ),
        ],
      ),
    );
  }
}
