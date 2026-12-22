import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';

/// Sign-in / sign-up screen (accounts are kept on the phone, see
/// services/auth_service.dart).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignedIn, this.auth = const AuthService()});

  final ValueChanged<AppUser> onSignedIn;
  final AuthService auth;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _signUp = false;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<AppUser> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await action();
      if (!mounted) return;
      widget.onSignedIn(user);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    _run(() => _signUp
        ? widget.auth.signUp(_nameCtrl.text, _emailCtrl.text, _passwordCtrl.text)
        : widget.auth.signIn(_emailCtrl.text, _passwordCtrl.text));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        color: AppColors.canvas,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                        alignment: Alignment.centerLeft, child: AppLogo(size: 64, dark: true)),
                    const SizedBox(height: 24),
                    Text('SideEffect Tracker', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 6),
                    Text('Track your medicines and symptoms, and see which may be side effects.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: AppColors.muted)),
                    const SizedBox(height: 28),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SegmentedButton<bool>(
                                segments: const [
                                  ButtonSegment(value: false, label: Text('Sign in')),
                                  ButtonSegment(value: true, label: Text('Create account')),
                                ],
                                selected: {_signUp},
                                onSelectionChanged: (s) => setState(() {
                                  _signUp = s.first;
                                  _error = null;
                                }),
                              ),
                              const SizedBox(height: 18),
                              if (_signUp) ...[
                                TextFormField(
                                  controller: _nameCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                      labelText: 'Full name',
                                      prefixIcon: Icon(Icons.person_outline)),
                                  validator: (v) =>
                                      (v ?? '').trim().isEmpty ? 'Please enter your name' : null,
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextFormField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                    labelText: 'E-mail', prefixIcon: Icon(Icons.mail_outline)),
                                validator: (v) => AuthService.isValidEmail(v ?? '')
                                    ? null
                                    : 'Please enter a valid e-mail',
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _passwordCtrl,
                                obscureText: _hidePassword,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _hidePassword ? 'Show password' : 'Hide password',
                                    icon: Icon(_hidePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined),
                                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                                  ),
                                ),
                                validator: (v) => (v ?? '').length < AuthService.minPasswordLength
                                    ? 'At least ${AuthService.minPasswordLength} characters'
                                    : null,
                                onFieldSubmitted: (_) => _signUp ? null : _submit(),
                              ),
                              if (_signUp) ...[
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _confirmCtrl,
                                  obscureText: _hidePassword,
                                  decoration: const InputDecoration(
                                      labelText: 'Repeat password',
                                      prefixIcon: Icon(Icons.lock_reset)),
                                  validator: (v) => v != _passwordCtrl.text
                                      ? 'The passwords are not the same'
                                      : null,
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 12),
                                Text(_error!,
                                    style: TextStyle(color: scheme.error),
                                    textAlign: TextAlign.center),
                              ],
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: _busy ? null : _submit,
                                child: _busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2))
                                    : Text(_signUp ? 'Create account' : 'Sign in'),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _busy ? null : () => _run(widget.auth.signInDemo),
                                icon: const Icon(Icons.play_circle_outline),
                                label: const Text('Try Demo Mode'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Educational prototype, not medical advice.\n'
                      'Your account and data stay on this device.',
                      textAlign: TextAlign.center,
                      style:
                          Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
