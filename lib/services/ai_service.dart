
import 'dart:convert';

import 'package:http/http.dart' as http;

class AiService {
  // Android emulator uses 10.0.2.2 to access your computer's localhost.
  static const String _baseUrl = 'http://10.0.2.2:5000/api';

  Future<String> createSessionToken() async {
    final response = await http.post(
      Uri.parse('$_baseUrl/ai/session'),
      headers: {
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Could not create Grok session: ${response.statusCode}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (data['success'] != true || data['token'] == null) {
      throw Exception(
        data['error'] ?? 'Grok did not return a session token.',
      );
    }

    return data['token'] as String;
  }
}
