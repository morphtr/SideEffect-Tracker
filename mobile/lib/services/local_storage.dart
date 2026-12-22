import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/diary_entry.dart';
import '../models/medicine.dart';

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
  static String get _takenKey => '${userPrefix}taken';
  static String get _recentKey => '${userPrefix}recent_searches';

  // ---- "Taken" ticks: which medicines were taken on which day ----

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// IDs of the medicines marked "Taken" on [day].
  Future<Set<String>> loadTaken(DateTime day) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_takenKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {...((map[_day(day)] as List<dynamic>?) ?? const []).cast<String>()};
    } catch (_) {
      return {};
    }
  }

  Future<void> saveTaken(DateTime day, Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> map = {};
    try {
      map = jsonDecode(prefs.getString(_takenKey) ?? '{}') as Map<String, dynamic>;
    } catch (_) {}
    map[_day(day)] = ids.toList();
    await prefs.setString(_takenKey, jsonEncode(map));
  }

  // ---- Recent searches on the Search screen ----

  Future<List<String>> loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_recentKey) ?? [];
  }

  Future<void> saveRecentSearches(List<String> names) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentKey, names);
  }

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
