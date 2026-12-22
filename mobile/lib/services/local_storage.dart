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
  static String get _takenKey => '${userPrefix}taken';
  static String get _moodKey => '${userPrefix}moods';
  static String get _testsKey => '${userPrefix}usability_tests';
  static String get _disclaimerKey => '${userPrefix}disclaimer_ok';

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

  // ---- Week 6: medicines taken, daily mood, usability tests ----

  /// Day key, e.g. "2026-12-22".
  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Ids of the medicines marked as taken on [day].
  Future<Set<String>> loadTaken(DateTime day) async {
    final map = await _readMap(_takenKey);
    return {...(map[dayKey(day)] as List<dynamic>? ?? []).cast<String>()};
  }

  Future<void> saveTaken(DateTime day, Set<String> ids) async {
    final map = await _readMap(_takenKey);
    map[dayKey(day)] = ids.toList();
    await _writeMap(_takenKey, map);
  }

  /// Mood of [day]: 0 = great ... 4 = unwell (null = not chosen).
  Future<int?> loadMood(DateTime day) async => (await _readMap(_moodKey))[dayKey(day)] as int?;

  Future<Map<String, int>> loadMoods() async =>
      (await _readMap(_moodKey)).map((k, v) => MapEntry(k, v as int));

  Future<void> saveMood(DateTime day, int mood) async {
    final map = await _readMap(_moodKey);
    map[dayKey(day)] = mood;
    await _writeMap(_moodKey, map);
  }

  Future<List<Map<String, dynamic>>> loadUsabilityTests() => _readList(_testsKey);

  Future<void> saveUsabilityTests(List<Map<String, dynamic>> tests) =>
      _writeList(_testsKey, tests);

  Future<bool> disclaimerAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_disclaimerKey) ?? false;
  }

  Future<void> acceptDisclaimer() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_disclaimerKey, true);
  }

  // ---- helpers ----

  Future<Map<String, dynamic>> _readMap(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeMap(String key, Map<String, dynamic> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(map));
  }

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
