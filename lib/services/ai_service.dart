
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'position_service.dart';

class AiService {
  static String get baseUrl => '${PositionService.baseUrl}/api';

  Future<String> createSessionToken() async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/ai/session'),
          headers: {'Content-Type': 'application/json'},
        )
        .timeout(const Duration(seconds: 15));

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode != 200 ||
        data['success'] != true ||
        data['token'] == null) {
      throw Exception(
        data['error'] ?? 'Could not create Grok session.',
      );
    }

    return data['token'] as String;
  }
}
