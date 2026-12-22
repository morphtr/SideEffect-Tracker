import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:sideeffect_tracker/services/api_client.dart';

/// A fake backend for tests: answers like Student 1's API, without a server.
/// Knows "aspirin" (and corrects "asprin"); every other drug is 404.
/// [offline] = true simulates a server that cannot be reached.
/// [gemini] = false simulates a backend without a Gemini key (502 on
/// /analyze-note), so the app must use its offline fallback.
ApiClient fakeApi({bool offline = false, bool gemini = true}) {
  const aspirinEffects = [
    {'side_effect': 'Nausea', 'frequency': 'common', 'freq_lower': 0.01, 'freq_upper': 1.0},
    {
      'side_effect': 'Dizziness',
      'frequency': 'infrequent',
      'freq_lower': 0.001,
      'freq_upper': 0.01
    },
    {'side_effect': 'Headache', 'frequency': 'unknown', 'freq_lower': null, 'freq_upper': null},
  ];

  bool isAspirin(String name) => ['aspirin', 'asprin'].contains(name.trim().toLowerCase());

  /// Same shape as db_helper.match_symptoms_for_medicines (+ openFDA).
  Map<String, dynamic> check(List<String> medicines, List<String> symptoms) {
    final checked = <Map<String, dynamic>>[];
    final matches = <Map<String, dynamic>>[];
    for (final med in medicines) {
      if (!isAspirin(med)) {
        checked.add({'query': med, 'matched_drug': null, 'found': false, 'typo_corrected': false});
        continue;
      }
      checked
          .add({'query': med, 'matched_drug': 'aspirin', 'found': true, 'typo_corrected': false});
      for (final s in symptoms) {
        for (final e in aspirinEffects) {
          if ((e['side_effect'] as String).toLowerCase() == s.toLowerCase()) {
            matches.add({
              'medicine': 'aspirin',
              'input_symptom': s,
              'side_effect': e['side_effect'],
              'frequency': e['frequency'],
              'freq_lower': e['freq_lower'],
              'freq_upper': e['freq_upper'],
              'openfda_reports': 1234,
            });
          }
        }
      }
    }
    final matched = matches.map((m) => m['input_symptom']).toSet();
    return {
      'medicines_checked': checked,
      'matched_count': matches.length,
      'matches': matches,
      'unmatched_symptoms': symptoms.where((s) => !matched.contains(s)).toList(),
    };
  }

  final client = MockClient((request) async {
    if (offline) throw http.ClientException('connection refused');

    final path = request.url.pathSegments;
    if (request.method == 'GET' && path.length == 3 && path[0] == 'drugs') {
      final name = path[1].toLowerCase();
      if (!isAspirin(name)) {
        return http.Response(jsonEncode({'detail': 'not found'}), 404);
      }
      return http.Response(
        jsonEncode({
          'query': path[1],
          'matched_drug': 'aspirin',
          'typo_corrected': name == 'asprin',
          'count': 3,
          'side_effects': aspirinEffects,
        }),
        200,
      );
    }

    if (request.method == 'POST' && request.url.path == '/analyze-note') {
      if (!gemini) {
        return http.Response(jsonEncode({'detail': 'Symptom extraction failed: API error'}), 502);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final note = (body['note'] as String).toLowerCase();
      // A tiny "Gemini": symptom -> SIDER term mapping.
      final mappings = [
        if (note.contains('dizzy'))
          {'symptom': 'dizziness', 'term': 'Dizziness', 'method': 'exact'},
        if (note.contains('itchy'))
          {'symptom': 'itchy skin', 'term': 'Pruritus', 'method': 'alias'},
        if (note.contains('chest pain'))
          {'symptom': 'chest pain', 'term': 'Chest pain', 'method': 'exact'},
      ];
      final result = check((body['medicines'] as List).cast<String>(),
          [for (final m in mappings) m['term'] as String]);
      return http.Response(
        jsonEncode({
          'note': body['note'],
          'extracted_symptoms': [for (final m in mappings) m['symptom']],
          'symptom_mappings': mappings,
          ...result,
        }),
        200,
      );
    }

    if (request.method == 'POST' && request.url.path == '/check-side-effects') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(check(
            (body['medicines'] as List).cast<String>(), (body['symptoms'] as List).cast<String>())),
        200,
      );
    }
    return http.Response('{"detail": "Not Found"}', 404);
  });
  return ApiClient(client: client, baseUrl: 'http://test');
}
