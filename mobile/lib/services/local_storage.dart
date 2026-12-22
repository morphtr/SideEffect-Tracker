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
  static String get _takenKey => '${userPrefix}taken';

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

  /// Week 7 task-based usability test: one item per participant session.
  /// Shared by all accounts on this device (the observer's device).
  static const _sessionsKey = 'usability_sessions';
  static const _changeKey = 'usability_change_note';

  Future<List<Map<String, dynamic>>> loadUsabilitySessions() => _readList(_sessionsKey);

  Future<void> saveUsabilitySessions(List<Map<String, dynamic>> sessions) =>
      _writeList(_sessionsKey, sessions);

  /// What was changed in the app between round 1 and round 2.
  Future<String> loadChangeNote() async =>
      (await SharedPreferences.getInstance()).getString(_changeKey) ?? '';

  Future<void> saveChangeNote(String note) async =>
      (await SharedPreferences.getInstance()).setString(_changeKey, note);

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

  /// My Medicines: IDs of the medicines ticked "Taken" on [day].
  Future<Set<String>> loadTaken(DateTime day) async {
    final all = await _readTaken();
    return {...?all[_dayKey(day)]};
  }

  /// Keeps only the last 30 days, so the list does not grow forever.
  Future<void> saveTaken(DateTime day, Set<String> ids) async {
    final all = await _readTaken();
    all[_dayKey(day)] = ids.toList();
    final keep = DateTime.now().subtract(const Duration(days: 30));
    all.removeWhere((k, _) => DateTime.parse(k).isBefore(keep));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_takenKey, jsonEncode(all));
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<Map<String, List<String>>> _readTaken() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_takenKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      return (jsonDecode(raw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, [for (final id in v as List<dynamic>) id as String]));
    } catch (_) {
      return {};
    }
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
