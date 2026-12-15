import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'services/api_client.dart';

void main() {
  runApp(SideEffectTrackerApp(api: ApiClient()));
}

class SideEffectTrackerApp extends StatelessWidget {
  const SideEffectTrackerApp({super.key, required this.api});

  /// Connection to the backend (tests pass a fake one).
  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SideEffect Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: HomeShell(api: api),
    );
  }
}
