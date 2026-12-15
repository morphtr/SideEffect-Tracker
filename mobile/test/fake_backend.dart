import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:sideeffect_tracker/services/api_client.dart';

/// A fake backend for tests: answers like Student 1's API, without a server.
/// Knows "aspirin" (and corrects "asprin"); every other drug is 404.
/// [offline] = true simulates a server that cannot be reached.
ApiClient fakeApi({bool offline = false}) {
  final client = MockClient((request) async {
    if (offline) throw http.ClientException('connection refused');

    final path = request.url.pathSegments;
    if (request.method == 'GET' && path.length == 3 && path[0] == 'drugs') {
      final name = path[1].toLowerCase();
      if (name != 'aspirin' && name != 'asprin') {
        return http.Response(jsonEncode({'detail': 'not found'}), 404);
      }
      return http.Response(
        jsonEncode({
          'query': path[1],
          'matched_drug': 'aspirin',
          'typo_corrected': name == 'asprin',
          'count': 3,
          'side_effects': [
            {'side_effect': 'Nausea', 'frequency': 'common', 'freq_lower': 0.01, 'freq_upper': 1.0},
            {'side_effect': 'Dizziness', 'frequency': 'infrequent', 'freq_lower': 0.001, 'freq_upper': 0.01},
            {'side_effect': 'Headache', 'frequency': 'unknown', 'freq_lower': null, 'freq_upper': null},
          ],
        }),
        200,
      );
    }
    return http.Response('{"detail": "Not Found"}', 404);
  });
  return ApiClient(client: client, baseUrl: 'http://test');
}
