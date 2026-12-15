import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/drug_info.dart';

/// Thrown when the server cannot be reached or gives an unexpected answer.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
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

  /// Server address. Can be changed without editing code:
  ///   flutter run --dart-define=API_URL=http://192.168.1.20:8000
  /// Defaults: the Android emulator reaches the PC as 10.0.2.2,
  /// Chrome / desktop use localhost.
  static String defaultBaseUrl() {
    const fromCommandLine = String.fromEnvironment('API_URL');
    if (fromCommandLine.isNotEmpty) return fromCommandLine;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  /// GET /drugs/{name}/side-effects
  /// Returns null if the drug is not in the SIDER database (404).
  /// [limit] = how many side effects to download (null = all).
  Future<DrugInfo?> getDrug(String name, {int? limit}) async {
    final uri = Uri.parse('$baseUrl/drugs/${Uri.encodeComponent(name.trim())}/side-effects')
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
}
