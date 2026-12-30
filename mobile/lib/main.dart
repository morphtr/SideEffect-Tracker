import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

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
      theme: buildAppTheme(),
      // Respect the phone's font size, but not so large that cards break.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
        child: child!,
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
