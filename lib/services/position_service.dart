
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

class RouteCoordinate {
  final double x;
  final double y;

  const RouteCoordinate({
    required this.x,
    required this.y,
  });

  factory RouteCoordinate.fromJson(Map<String, dynamic> json) {
    return RouteCoordinate(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }
}

class NavigationStatus {
  final bool destinationReached;
  final String message;
  final String? destinationName;
  final String? destinationId;
  final List<RouteCoordinate> route;
  final RouteCoordinate? destinationPosition;
  final double routeDistance;
  final String? nextInstruction;

  const NavigationStatus({
    required this.destinationReached,
    required this.message,
    this.destinationName,
    this.destinationId,
    this.route = const [],
    this.destinationPosition,
    this.routeDistance = 0,
    this.nextInstruction,
  });

  factory NavigationStatus.fromJson(Map<String, dynamic> json) {
    final navigation = Map<String, dynamic>.from(
      json['navigation'] ?? {},
    );

    final destination = navigation['destination'];

    final destinationMap = destination is Map
        ? Map<String, dynamic>.from(destination)
        : <String, dynamic>{};

    final rawRoute = navigation['route'];

    final route = rawRoute is List
        ? rawRoute
            .whereType<Map>()
            .map(
              (point) => RouteCoordinate.fromJson(
                Map<String, dynamic>.from(point),
              ),
            )
            .toList()
        : <RouteCoordinate>[];

    final rawDestinationPosition =
        navigation['destinationPosition'];

    RouteCoordinate? destinationPosition;

    if (rawDestinationPosition is Map) {
      destinationPosition = RouteCoordinate.fromJson(
        Map<String, dynamic>.from(rawDestinationPosition),
      );
    }

    return NavigationStatus(
      destinationReached:
          navigation['destinationReached'] == true,
      message: navigation['message']?.toString() ??
          'Waiting for position',
      destinationName: destinationMap['name']?.toString(),
      destinationId: destinationMap['spaceId']?.toString(),
      route: route,
      destinationPosition: destinationPosition,
      routeDistance:
          (navigation['routeDistance'] as num?)?.toDouble() ?? 0,
      nextInstruction:
          navigation['nextInstruction']?.toString(),
    );
  }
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
      location: position['location']?.toString() ?? 'Unknown',
      beaconId: position['beaconId']?.toString() ?? '',
      rssi: position['rssi'] != null
          ? (position['rssi'] as num).toInt()
          : null,
      confidence: (position['confidence'] as num?)?.toDouble() ?? 0,
      signalStatus: position['signalStatus']?.toString() ?? 'lost',
      signalAgeMs: position['signalAgeMs'] != null
          ? (position['signalAgeMs'] as num).toInt()
          : null,
    );
  }

  Future<UserPosition?> getPosition() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/position/$deviceId'))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode != 200) {
        debugPrint('Position API error: ${response.statusCode}');
        return null;
      }

      final data = Map<String, dynamic>.from(
        jsonDecode(response.body),
      );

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

  Future<void> startNavigation(String destinationId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/navigation/$deviceId/destination'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'destinationId': destinationId}),
        )
        .timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      throw Exception(
        'Could not start navigation: ${response.body}',
      );
    }
  }

  Future<void> cancelNavigation() async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/api/navigation/$deviceId/destination'),
        )
        .timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      throw Exception(
        'Could not cancel navigation: ${response.body}',
      );
    }
  }

  Future<NavigationStatus> getNavigationStatus() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/navigation/$deviceId'))
        .timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      throw Exception(
        'Navigation status error: ${response.body}',
      );
    }

    return NavigationStatus.fromJson(
      Map<String, dynamic>.from(
        jsonDecode(response.body),
      ),
    );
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
      throw Exception(
        'Could not switch position mode: ${response.body}',
      );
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
      throw Exception(
        'Manual position update failed: ${response.body}',
      );
    }

    final data = Map<String, dynamic>.from(
      jsonDecode(response.body),
    );

    return _parsePosition(
      Map<String, dynamic>.from(data['position']),
    );
  }
}
