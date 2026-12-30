import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/turkish_names.dart';
import '../models/drug_info.dart';
import '../models/drug_safety.dart';

/// Thrown when the server cannot be reached or gives an unexpected answer.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}

/// Thrown when the backend works but Gemini (Student 2's part) does not:
/// no API key, no internet, or a bad Gemini answer (HTTP 502).
class GeminiUnavailableException extends ApiException {
  const GeminiUnavailableException(super.message);
}

/// WEEK 5 — Talks to Student 1's backend (FastAPI).
/// All network code is in this one class; the screens only call its methods.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? defaultBaseUrl();

  final http.Client _client;
  final String baseUrl;

  static const _timeout = Duration(seconds: 10);

  /// Gemini + openFDA can take longer than a database lookup.
  static const _analyzeTimeout = Duration(seconds: 60);

  /// Server address. Can be changed without editing code:
  ///   flutter run --dart-define=API_URL=http://192.168.1.20:8000
  /// Defaults: the web demo uses the server it was opened from, the Android
  /// emulator reaches the PC as 10.0.2.2, desktop uses localhost.
  static String defaultBaseUrl() {
    const fromCommandLine = String.fromEnvironment('API_URL');
    if (fromCommandLine.isNotEmpty) return fromCommandLine;
    // Web demo: the app is served by the backend itself, so use the same
    // address the page was opened from (works on any port).
    if (kIsWeb && Uri.base.scheme.startsWith('http') && Uri.base.path.startsWith('/app')) {
      return Uri.base.origin;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  /// GET /drugs/{name}/side-effects
  /// Returns null if the drug is not in the SIDER database (404).
  /// [limit] = how many side effects to download (null = all).
  Future<DrugInfo?> getDrug(String name, {int? limit}) async {
    if (isMissingFromDatabase(name)) return null;
    final uri = Uri.parse('$baseUrl/drugs/${Uri.encodeComponent(databaseName(name))}/side-effects')
        .replace(queryParameters: limit == null ? null : {'limit': '$limit'});

    final http.Response response;
    try {
      response = await _client.get(uri).timeout(_timeout);
    } catch (_) {
      throw ApiException('Cannot reach the server ($baseUrl).');
    }

    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw ApiException('Server error ${response.statusCode}.');
    }
    return DrugInfo.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  /// WEEK 6 — POST /analyze-note (Student 1's endpoint that uses
  /// Student 2's Gemini function):
  /// diary note + medicines in -> symptoms, SIDER matches, openFDA counts out.
  Future<Map<String, dynamic>> analyzeNote(List<String> medicines, String note) =>
      _postJson('/analyze-note', {'medicines': medicines, 'note': note}, timeout: _analyzeTimeout);

  /// WEEK 6 — POST /check-side-effects (no Gemini): used when Gemini is not
  /// available and the app found the symptoms itself.
  Future<Map<String, dynamic>> checkSideEffects(List<String> medicines, List<String> symptoms) =>
      _postJson('/check-side-effects', {'medicines': medicines, 'symptoms': symptoms},
          timeout: _analyzeTimeout);

  /// POST /pre-check-drug: is there a reason to ask a doctor before taking
  /// [drug]? Returns null if the medicine is not known (404).
  Future<DrugCheck?> preCheckDrug(
    String drug, {
    required List<String> medicines,
    required List<String> allergies,
    required List<String> conditions,
  }) async {
    if (isMissingFromDatabase(drug)) return null;
    // What is sent -> what the user wrote, for the answer.
    final written = {
      for (final n in [...allergies, ...medicines, drug]) databaseName(n): n.trim(),
    };
    final http.Response response;
    try {
      response = await _client
          .post(Uri.parse('$baseUrl/pre-check-drug'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'candidate_drug': databaseName(drug),
                'current_medicines': [for (final m in medicines) databaseName(m)],
                'allergies': [for (final a in allergies) databaseName(a)],
                'chronic_conditions': conditions,
              }))
          .timeout(_analyzeTimeout);
    } catch (_) {
      throw ApiException('Cannot reach the server ($baseUrl).');
    }
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) throw ApiException('Server error ${response.statusCode}.');
    return DrugCheck.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
        typed: drug.trim(), written: written);
  }

  /// GET /drugs/{name}/equivalents: brands with the same active ingredient.
  /// Returns null if the medicine is not known (404).
  Future<Equivalents?> getEquivalents(String name) async {
    if (isMissingFromDatabase(name)) return null;
    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('$baseUrl/drugs/${Uri.encodeComponent(databaseName(name))}/equivalents'))
          .timeout(_timeout);
    } catch (_) {
      throw ApiException('Cannot reach the server ($baseUrl).');
    }
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) throw ApiException('Server error ${response.statusCode}.');
    return Equivalents.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>)
        .withExtraBrands(except: name);
  }

  Future<Map<String, dynamic>> _postJson(String path, Map<String, dynamic> body,
      {required Duration timeout}) async {
    final http.Response response;
    try {
      response = await _client
          .post(Uri.parse('$baseUrl$path'),
              headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
          .timeout(timeout);
    } catch (_) {
      throw ApiException('Cannot reach the server ($baseUrl).');
    }
    if (response.statusCode == 502) {
      throw const GeminiUnavailableException('Gemini is not available.');
    }
    if (response.statusCode != 200) {
      throw ApiException('Server error ${response.statusCode}.');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
