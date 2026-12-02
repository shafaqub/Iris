import 'package:flutter/material.dart';

enum AssistantVisualState { idle, listening, speaking }

class NavigationInstruction {
  const NavigationInstruction({
    required this.text,
    this.landmark,
    this.distance,
    this.remainingTime,
  });

  final String text;
  final String? landmark;
  final String? distance;
  final String? remainingTime;
}

class NavigationSession extends ChangeNotifier {
  AssistantVisualState assistantState = AssistantVisualState.idle;
  bool isMuted = false;
  String assistantMessage =
      'Hello! Where are you right now, and where would you like to go?';
  String? currentLocation;
  String? destination;
  NavigationInstruction? instruction;
  List<Offset> routePoints = const [];
  Offset? destinationPosition;
  bool get isRouteReady => _isRouteReady;

  bool _isRouteReady = false;

  void setAssistantState(AssistantVisualState value) {
    assistantState = value;
    notifyListeners();
  }

  void setMuted(bool value) {
    isMuted = value;
    notifyListeners();
  }

  void showAssistantResponse(String message) {
    assistantMessage = message;
    notifyListeners();
  }

  void updateRecognizedLocations({
    String? currentLocation,
    String? destination,
  }) {
    if (currentLocation != null) this.currentLocation = currentLocation;
    if (destination != null) this.destination = destination;
    notifyListeners();
  }

  void updateInstruction(NavigationInstruction value) {
    instruction = value;
    notifyListeners();
  }

  void updateRoute({
    required List<Offset> points,
    Offset? destinationPosition,
  }) {
    routePoints = List.unmodifiable(points);
    this.destinationPosition = destinationPosition;
    notifyListeners();
  }

  void markRouteReady({String? currentLocation, String? destination}) {
    if (currentLocation != null) this.currentLocation = currentLocation;
    if (destination != null) this.destination = destination;

    if (this.currentLocation?.trim().isNotEmpty != true ||
        this.destination?.trim().isNotEmpty != true) {
      throw StateError(
        'Both current location and destination are required before navigation.',
      );
    }

    _isRouteReady = true;
    notifyListeners();
  }

  void resetNavigation() {
    _isRouteReady = false;
    currentLocation = null;
    destination = null;
    instruction = null;
    routePoints = const [];
    destinationPosition = null;
    assistantState = AssistantVisualState.idle;
    notifyListeners();
  }
}
