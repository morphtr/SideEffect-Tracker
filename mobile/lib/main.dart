import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';

void main() {
  runApp(const SideEffectTrackerApp());
}

class SideEffectTrackerApp extends StatelessWidget {
  const SideEffectTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SideEffect Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}
