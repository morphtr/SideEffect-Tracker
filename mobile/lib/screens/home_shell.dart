import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import 'diary_screen.dart';
import 'medicine_list_screen.dart';
import 'report_screen.dart';

/// Holds the 3 main screens and the bottom navigation bar.
/// IndexedStack keeps each screen alive, so switching tabs
/// does not lose what the user was typing.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.api});

  final ApiClient api;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = _startTab();

  /// Web demo only: ".../app/?tab=diary" opens the Diary tab directly.
  /// On the phone there is no "?tab=", so the app starts on Medicines (0).
  static int _startTab() {
    const tabs = ['medicines', 'diary', 'report'];
    final index = tabs.indexOf(Uri.base.queryParameters['tab'] ?? '');
    return index == -1 ? 0 : index;
  }

  late final List<Widget> _screens = [
    MedicineListScreen(api: widget.api),
    const DiaryScreen(),
    const ReportScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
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
