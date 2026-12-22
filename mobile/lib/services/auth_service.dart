import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/demo_data.dart';
import 'local_storage.dart';

/// A signed-in user.
class AppUser {
  final String name;
  final String email;

  const AppUser({required this.name, required this.email});

  /// "Mustafa Koçum" -> "MK"
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  /// Signed in with "Try Demo Mode" (sample data).
  bool get isDemo => email == AuthService.demoEmail;
}

/// Shown to the user when sign-in or sign-up fails.
class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Sign-up, sign-in and sign-out ON THE PHONE (prototype).
///
/// The backend has no user accounts yet, so accounts are kept on the
/// device with shared_preferences. The password itself is never stored:
/// only a random salt and SHA-256(salt + password). Each user's medicines
/// and notes are kept apart (see LocalStorage.userPrefix).
class AuthService {
  const AuthService();

  static const _usersKey = 'users';
  static const _sessionKey = 'session_email';

  /// Demo account for the presentation ("Use demo account" button).
  static const demoName = 'Demo User';
  static const demoEmail = 'demo@sideeffect.app';
  static const demoPassword = 'demo1234';

  static const minPasswordLength = 6;

  /// The user who is signed in, or null.
  Future<AppUser?> currentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_sessionKey);
    if (email == null) return null;
    final record = (await _users(prefs))[email];
    if (record == null) return null;
    _open(email);
    return AppUser(name: record['name'] as String, email: email);
  }

  Future<AppUser> signUp(String name, String email, String password) async {
    name = name.trim();
    email = email.trim().toLowerCase();
    if (name.isEmpty) throw const AuthException('Please enter your name.');
    if (!isValidEmail(email)) throw const AuthException('Please enter a valid e-mail.');
    if (password.length < minPasswordLength) {
      throw const AuthException('The password must have at least $minPasswordLength characters.');
    }
    final prefs = await SharedPreferences.getInstance();
    final users = await _users(prefs);
    if (users.containsKey(email)) {
      throw const AuthException('There is already an account with this e-mail.');
    }
    final salt = _newSalt();
    users[email] = {
      'name': name,
      'salt': salt,
      'hash': hashPassword(salt, password),
      'createdAt': DateTime.now().toIso8601String(),
    };
    await prefs.setString(_usersKey, jsonEncode(users));
    await prefs.setString(_sessionKey, email);
    _open(email);
    return AppUser(name: name, email: email);
  }

  Future<AppUser> signIn(String email, String password) async {
    email = email.trim().toLowerCase();
    final prefs = await SharedPreferences.getInstance();
    final record = (await _users(prefs))[email];
    // Same message for "no such user" and "wrong password" on purpose.
    if (record == null ||
        hashPassword(record['salt'] as String, password) != record['hash']) {
      throw const AuthException('Wrong e-mail or password.');
    }
    await prefs.setString(_sessionKey, email);
    _open(email);
    return AppUser(name: record['name'] as String, email: email);
  }

  /// Signs in to the demo account, creating it the first time.
  /// Demo Mode: the demo account, filled with sample data the first time.
  Future<AppUser> signInDemo() async {
    AppUser user;
    try {
      user = await signIn(demoEmail, demoPassword);
    } on AuthException {
      user = await signUp(demoName, demoEmail, demoPassword);
    }
    await seedDemoData();
    return user;
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    LocalStorage.userPrefix = '';
  }

  // ---- helpers ----

  static bool isValidEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());

  static String hashPassword(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _newSalt() {
    final random = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => random.nextInt(256)));
  }

  void _open(String email) => LocalStorage.userPrefix = 'user:$email:';

  Future<Map<String, Map<String, dynamic>>> _users(SharedPreferences prefs) async {
    final raw = prefs.getString(_usersKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v as Map<String, dynamic>));
    } catch (_) {
      return {};
    }
  }
}
