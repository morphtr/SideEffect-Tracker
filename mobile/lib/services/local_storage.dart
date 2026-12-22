import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../models/user_profile.dart';

/// Saves data on the phone using shared_preferences (key-value storage).
/// Lists are stored as JSON strings.
///
/// Why this and not a database? The data is small (a few medicines and
/// notes) and this is temporary: from Week 5 the real data comes from
/// the backend API. All storage code is in this one class, so it can be
/// replaced later without touching the screens.
class LocalStorage {
  const LocalStorage();

  /// Each signed-in user has their own medicines and notes: the keys get
  /// a prefix with the user's e-mail (set by AuthService at sign-in).
  static String userPrefix = '';

  static String get _medicinesKey => '${userPrefix}medicines';
  static String get _diaryKey => '${userPrefix}diary_entries';
  static String get _disclaimerKey => '${userPrefix}disclaimer_ok';
  static String get _profileKey => '${userPrefix}profile';

  Future<List<Medicine>> loadMedicines() async {
    final list = await _readList(_medicinesKey);
    return list.map(Medicine.fromJson).toList();
  }

  Future<void> saveMedicines(List<Medicine> medicines) =>
      _writeList(_medicinesKey, medicines.map((m) => m.toJson()).toList());

  Future<List<DiaryEntry>> loadDiaryEntries() async {
    final list = await _readList(_diaryKey);
    return list.map(DiaryEntry.fromJson).toList();
  }

  Future<void> saveDiaryEntries(List<DiaryEntry> entries) =>
      _writeList(_diaryKey, entries.map((e) => e.toJson()).toList());

  // ---- Week 6: first-start notice, user testing ----

  /// User-testing answers of the real participants. Saved for the whole
  /// device (not per account), because participants may use the demo.
  static const _feedbackKey = 'user_testing_feedback';

  Future<List<Map<String, dynamic>>> loadFeedback() => _readList(_feedbackKey);

  Future<void> saveFeedback(List<Map<String, dynamic>> answers) =>
      _writeList(_feedbackKey, answers);

  Future<bool> disclaimerAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_disclaimerKey) ?? false;
  }

  Future<void> acceptDisclaimer() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_disclaimerKey, true);
  }

  /// Profile screen: age, gender, allergies, chronic conditions.
  Future<UserProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null || raw.isEmpty) return const UserProfile();
    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const UserProfile(); // corrupted: start empty
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  // ---- helpers ----

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      // Corrupted data: start with an empty list instead of crashing.
      return [];
    }
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(list));
  }
}
