import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';

void main() {
  runApp(SideEffectTrackerApp(api: ApiClient()));
}

class SideEffectTrackerApp extends StatelessWidget {
  const SideEffectTrackerApp({super.key, required this.api});

  /// Connection to the backend (tests pass a fake one).
  final ApiClient api;

  static const seed = Color(0xFF14A79A); // turquoise

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: seed).copyWith(
      primary: const Color(0xFF0F7A70), // dark turquoise / green
      primaryContainer: const Color(0xFFD5F3EF),
    );
    return MaterialApp(
      title: 'SideEffect Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5FAF9),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5FAF9),
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: TextStyle(
              fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF0F2E2B)),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFDCE8E6)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7FAF9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: scheme.primaryContainer,
          surfaceTintColor: Colors.transparent,
        ),
        chipTheme: const ChipThemeData(
          shape: StadiumBorder(side: BorderSide(color: Color(0xFFDCE8E6))),
        ),
      ),
      home: AuthGate(api: api),
    );
  }
}

/// Shows the sign-in screen, or the app when a user is signed in.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.api, this.auth = const AuthService()});

  final ApiClient api;
  final AuthService auth;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AppUser? _user;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    widget.auth.currentUser().then((user) {
      if (!mounted) return;
      setState(() {
        _user = user;
        _checking = false;
      });
    });
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = _user;
    if (user == null) {
      return LoginScreen(
        auth: widget.auth,
        onSignedIn: (u) => setState(() => _user = u),
      );
    }
    return HomeShell(
      key: ValueKey(user.email), // new user -> fresh screens and data
      api: widget.api,
      user: user,
      onSignOut: _signOut,
    );
  }
}
