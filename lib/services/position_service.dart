
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class UserPosition {
  final double x;
  final double y;
  final String location;
  final String beaconId;
  final int? rssi;
  final double confidence;
  final String signalStatus;
  final int? signalAgeMs;

  const UserPosition({
    required this.x,
    required this.y,
    required this.location,
    required this.beaconId,
    required this.rssi,
    required this.confidence,
    required this.signalStatus,
    required this.signalAgeMs,
  });

  bool get hasActiveSignal => signalStatus == 'active';
}

class PositionService {
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:5000';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000';
    }

    return 'http://192.168.1.11:5000';
  }

  static const String deviceId = 'user_001';

  UserPosition _parsePosition(Map<String, dynamic> position) {
    return UserPosition(
      x: (position['x'] as num).toDouble(),
      y: (position['y'] as num).toDouble(),
      location: position['location'] ?? 'Unknown',
      beaconId: position['beaconId'] ?? '',
      rssi: position['rssi'] != null
          ? (position['rssi'] as num).toInt()
          : null,
      confidence: (position['confidence'] as num?)?.toDouble() ?? 0,
      signalStatus: position['signalStatus'] ?? 'lost',
      signalAgeMs: position['signalAgeMs'] != null
          ? (position['signalAgeMs'] as num).toInt()
          : null,
    );
  }

  Future<UserPosition?> getPosition() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/position/$deviceId'))
          .timeout(const Duration(seconds: 2));

      if (response.statusCode != 200) {
        debugPrint('Position API error: ${response.statusCode}');
        return null;
      }

      final data = jsonDecode(response.body);
      final position = data['position'];

      if (position == null) return null;

      return _parsePosition(
        Map<String, dynamic>.from(position),
      );
    } catch (e) {
      debugPrint('Could not get position: $e');
      return null;
    }
  }

  Future<void> setPositionMode(String mode) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/position/$deviceId/mode'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'mode': mode}),
        )
        .timeout(const Duration(seconds: 3));

    if (response.statusCode != 200) {
      throw Exception('Could not switch position mode: ${response.body}');
    }
  }

  Future<UserPosition> updateManualPosition(
    double x,
    double y,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/position/$deviceId/manual'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'x': x,
            'y': y,
          }),
        )
        .timeout(const Duration(seconds: 3));

    if (response.statusCode != 200) {
      throw Exception('Manual position update failed: ${response.body}');
    }

    final data = jsonDecode(response.body);
    return _parsePosition(
      Map<String, dynamic>.from(data['position']),
    );
  }
}
