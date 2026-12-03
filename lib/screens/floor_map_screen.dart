
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/navigation_session.dart';
import '../services/position_service.dart';
import '../widgets/assistant_microphone_button.dart';
import '../widgets/floor_map_painter.dart';

class FloorMapScreen extends StatefulWidget {
  const FloorMapScreen({
    required this.session,
    this.onMicrophonePressed,
    this.onMuteChanged,
    this.onNavigationAnnouncement,
    super.key,
  });

  final NavigationSession session;
  final ValueChanged<NavigationSession>? onMicrophonePressed;
  final ValueChanged<bool>? onMuteChanged;
  final Future<void> Function(String message)? onNavigationAnnouncement;

  @override
  State<FloorMapScreen> createState() => _FloorMapScreenState();
}

class _FloorMapScreenState extends State<FloorMapScreen> {
  final PositionService positionService = PositionService();

  Timer? positionTimer;

  Offset userPosition = const Offset(0.128, 0.22);

  // Heading: 0 = north, pi/2 = east, pi = south, -pi/2 = west.
  double _heading = 0;

  bool _isPolling = false;
  bool _isStartingNavigation = false;
  bool _isMovingManually = false;
  bool _destinationReached = false;
  bool _manualMode = false;
  bool _startingLocationAnnounced = false;
  bool _arrivalAnnounced = false;

  String? _lastRequestedDestination;
  String? _currentLocation;
  String? _lastAnnouncedGuidance;

  String _navigationMessage = 'Waiting for route details';

  List<Offset> _routePoints = [];
  Offset? _destinationPosition;

  static const double _movementStep = 20 / 1600;
  static const double _offRouteThreshold = 95;

  String get _facingDirection {
    final degrees = (_heading * 180 / math.pi + 360) % 360;

    if (degrees >= 315 || degrees < 45) return 'north';
    if (degrees >= 45 && degrees < 135) return 'east';
    if (degrees >= 135 && degrees < 225) return 'south';
    return 'west';
  }

  @override
  void initState() {
    super.initState();

    widget.session.addListener(_handleSessionChanged);

    startTracking();
    _syncDestination();
  }

  @override
  void didUpdateWidget(covariant FloorMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_handleSessionChanged);
      widget.session.addListener(_handleSessionChanged);

      _lastRequestedDestination = null;
      _syncDestination();
    }
  }

  void _handleSessionChanged() {
    if (!mounted) return;

    setState(() {});
    _syncDestination();
  }

  Future<void> _announce(String message) async {
    if (!mounted || message.trim().isEmpty) return;

    try {
      await widget.onNavigationAnnouncement?.call(message);
    } catch (error) {
      debugPrint('Iris announcement failed: $error');
    }
  }

  // ------------------------------------------------------------
  // LOCATION ESTIMATION
  // ------------------------------------------------------------

  String _locationFromCoordinates(double x, double y) {
    final point = Offset(
      x * FloorMapPainter.floorSize.width,
      y * FloorMapPainter.floorSize.height,
    );

    for (final room in FloorMapPainter.rooms) {
      if (room.bounds.contains(point)) {
        return room.name;
      }
    }

    if (FloorMapPainter.corridor.contains(point)) {
      return 'Main Corridor';
    }

    return 'an open area on this floor';
  }

  String _getCurrentLocation(double x, double y, String? backendLocation) {
    if (backendLocation != null &&
        backendLocation.trim().isNotEmpty &&
        backendLocation.toLowerCase() != 'unknown') {
      return backendLocation;
    }

    return _locationFromCoordinates(x, y);
  }

  // ------------------------------------------------------------
  // DESTINATION
  // ------------------------------------------------------------

  String? _destinationId(String? destination) {
    if (destination == null || destination.trim().isEmpty) {
      return null;
    }

    final value = destination
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    switch (value) {
      case 'lab':
      case 'computerlab':
        return 'LAB';
      case 'lc304':
        return 'LC304';
      case 'lc305':
        return 'LC305';
      case 'lc306':
        return 'LC306';
      case 'lc307':
        return 'LC307';
      case 'lc308':
        return 'LC308';
      case 'washroom':
      case 'restroom':
      case 'bathroom':
        return 'WASHROOM';
      case 'lift':
      case 'elevator':
        return 'LIFT';
      case 'stairs':
      case 'staircase':
        return 'STAIRS';
      default:
        return null;
    }
  }

  Future<void> _syncDestination() async {
    if (!mounted || _isStartingNavigation) return;

    final destination = widget.session.destination;
    final destinationId = _destinationId(destination);

    if (destination == null || destination.trim().isEmpty) {
      if (_lastRequestedDestination != null) {
        _lastRequestedDestination = null;
        _destinationReached = false;
        _startingLocationAnnounced = false;
        _arrivalAnnounced = false;
        _lastAnnouncedGuidance = null;

        _clearRoute();

        try {
          await positionService.cancelNavigation();

          if (mounted) {
            setState(() {
              _navigationMessage = 'Navigation cancelled';
            });
          }
        } catch (error) {
          debugPrint('Navigation cancellation error: $error');
        }
      }
      return;
    }

    if (destinationId == null) return;
    if (_lastRequestedDestination == destinationId) return;

    _isStartingNavigation = true;

    try {
      await positionService.startNavigation(destinationId);

      if (!mounted) return;

      _lastRequestedDestination = destinationId;
      _destinationReached = false;
      _startingLocationAnnounced = false;
      _arrivalAnnounced = false;
      _lastAnnouncedGuidance = null;

      setState(() {
        _navigationMessage = 'Navigating to $destination';
      });

      await _updateNavigationStatus();
    } catch (error) {
      debugPrint('Could not start navigation: $error');

      if (mounted) {
        setState(() {
          _navigationMessage = 'Could not start navigation';
        });
      }
    } finally {
      _isStartingNavigation = false;
    }
  }

  void _clearRoute() {
    _routePoints = [];
    _destinationPosition = null;

    widget.session.updateRoute(
      points: const [],
      destinationPosition: null,
    );
  }

  // ------------------------------------------------------------
  // PLAYER FACING
  // ------------------------------------------------------------

  void _rotateLeft() {
    setState(() {
      _heading -= math.pi / 2;
      _heading = _normalizeHeading(_heading);
      _navigationMessage = 'Facing $_facingDirection';
    });

    _announce('You are now facing $_facingDirection.');
    _refreshGuidanceAfterRotation();
  }

  void _rotateRight() {
    setState(() {
      _heading += math.pi / 2;
      _heading = _normalizeHeading(_heading);
      _navigationMessage = 'Facing $_facingDirection';
    });

    _announce('You are now facing $_facingDirection.');
    _refreshGuidanceAfterRotation();
  }

  double _normalizeHeading(double value) {
    while (value > math.pi) {
      value -= 2 * math.pi;
    }

    while (value < -math.pi) {
      value += 2 * math.pi;
    }

    return value;
  }

  Future<void> _refreshGuidanceAfterRotation() async {
    if (_lastRequestedDestination != null) {
      await _updateNavigationStatus();
    }
  }

  // ------------------------------------------------------------
  // MANUAL MOVEMENT
  // ------------------------------------------------------------

  Future<void> _moveUser(double dx, double dy) async {
    if (_isMovingManually) return;

    _isMovingManually = true;

    try {
      if (!_manualMode) {
        await positionService.setPositionMode('keyboard');
        _manualMode = true;
      }

      final nextPosition = Offset(
        (userPosition.dx + dx).clamp(0.04, 0.96).toDouble(),
        (userPosition.dy + dy).clamp(0.08, 0.90).toDouble(),
      );

      final updated = await positionService.updateManualPosition(
        nextPosition.dx,
        nextPosition.dy,
      );

      if (!mounted) return;

      // Movement direction also updates the facing arrow.
      _heading = math.atan2(dx, -dy);
      _heading = _normalizeHeading(_heading);

      final location = _locationFromCoordinates(updated.x, updated.y);

      setState(() {
        userPosition = Offset(updated.x, updated.y);
        _currentLocation = location;
        _navigationMessage = 'Facing $_facingDirection';
      });

      widget.session.updateRecognizedLocations(
        currentLocation: location,
        destination: widget.session.destination,
      );

      await _updateNavigationStatus();
    } catch (error) {
      debugPrint('Manual movement failed: $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not move user: $error'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } finally {
      _isMovingManually = false;
    }
  }

  Future<void> _switchToBle() async {
    try {
      await positionService.setPositionMode('ble');

      if (!mounted) return;

      setState(() {
        _manualMode = false;
        _navigationMessage = 'Following beacon position';
      });

      await updatePosition();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('BLE tracking enabled'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (error) {
      debugPrint('Could not enable BLE mode: $error');
    }
  }

  // ------------------------------------------------------------
  // POSITION TRACKING
  // ------------------------------------------------------------

  void startTracking() {
    unawaited(updatePosition());

    positionTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => updatePosition(),
    );
  }

  Future<void> updatePosition() async {
    if (_isPolling || _isMovingManually || _manualMode) return;

    _isPolling = true;

    try {
      final position = await positionService.getPosition();

      if (!mounted) return;

      if (position != null) {
        final location = _getCurrentLocation(
          position.x,
          position.y,
          position.location,
        );

        setState(() {
          userPosition = Offset(position.x, position.y);
          _currentLocation = location;
        });

        widget.session.updateRecognizedLocations(
          currentLocation: location,
          destination: widget.session.destination,
        );

        debugPrint(
          'Player location: $location, facing: $_facingDirection',
        );
      }

      await _updateNavigationStatus();
    } catch (error) {
      debugPrint('Tracking error: $error');
    } finally {
      _isPolling = false;
    }
  }

  // ------------------------------------------------------------
  // ROUTE GEOMETRY
  // ------------------------------------------------------------

  double _distanceToRoute(Offset point, List<Offset> route) {
    if (route.length < 2) return double.infinity;

    double minimum = double.infinity;

    for (int i = 0; i < route.length - 1; i++) {
      final start = route[i];
      final end = route[i + 1];
      final segment = end - start;

      final lengthSquared =
          segment.dx * segment.dx + segment.dy * segment.dy;

      if (lengthSquared == 0) continue;

      final projection = (
        ((point.dx - start.dx) * segment.dx +
            (point.dy - start.dy) * segment.dy) /
        lengthSquared
      ).clamp(0.0, 1.0);

      final nearest = Offset(
        start.dx + segment.dx * projection,
        start.dy + segment.dy * projection,
      );

      final distance = (point - nearest).distance;

      if (distance < minimum) {
        minimum = distance;
      }
    }

    return minimum;
  }

  String _buildGuidance(NavigationStatus status) {
    if (status.destinationReached) {
      return 'You have arrived at your destination.';
    }

    if (status.route.length < 2) {
      return status.nextInstruction ??
          'I am waiting for a reliable route.';
    }

    final current = status.route.first;
    RouteCoordinate? next;

    for (final point in status.route.skip(1)) {
      final difference = Offset(
        point.x - current.x,
        point.y - current.y,
      );

      if (difference.distance > 0.003) {
        next = point;
        break;
      }
    }

    if (next == null) {
      return 'Continue along the highlighted route.';
    }

    final target = Offset(
      next.x - current.x,
      next.y - current.y,
    );

    // Convert the player's compass-like heading to map coordinates.
    final facing = Offset(
      math.sin(_heading),
      -math.cos(_heading),
    );

    final dot = facing.dx * target.dx + facing.dy * target.dy;
    final cross = facing.dx * target.dy - facing.dy * target.dx;

    final angle = math.atan2(cross, dot);

    if (angle.abs() < 0.45) {
      return 'Continue straight. You are facing $_facingDirection.';
    }

    if (angle > 0) {
      return 'Turn right. You are currently facing $_facingDirection.';
    }

    return 'Turn left. You are currently facing $_facingDirection.';
  }

  // ------------------------------------------------------------
  // IRIS LOCATION REQUEST
  // ------------------------------------------------------------

  Future<void> _tellIrisLocation() async {
    final location = _currentLocation ??
        _locationFromCoordinates(userPosition.dx, userPosition.dy);

    final message =
        'You are currently at $location. '
        'You are facing $_facingDirection.';

    setState(() {
      _currentLocation = location;
      _navigationMessage = message;
    });

    widget.session.updateRecognizedLocations(
      currentLocation: location,
      destination: widget.session.destination,
    );

    await _announce(message);
  }

  // ------------------------------------------------------------
  // LIVE NAVIGATION
  // ------------------------------------------------------------

  Future<void> _updateNavigationStatus() async {
    if (_lastRequestedDestination == null) return;

    try {
      final status = await positionService.getNavigationStatus();

      if (!mounted) return;

      if (status.destinationId != null &&
          status.destinationId != _lastRequestedDestination) {
        return;
      }

      final currentPixelPosition = Offset(
        userPosition.dx * FloorMapPainter.floorSize.width,
        userPosition.dy * FloorMapPainter.floorSize.height,
      );

      final wasOffRoute = _routePoints.length > 1 &&
          _distanceToRoute(currentPixelPosition, _routePoints) >
              _offRouteThreshold;

      final route = status.route
          .map(
            (point) => Offset(
              point.x * FloorMapPainter.floorSize.width,
              point.y * FloorMapPainter.floorSize.height,
            ),
          )
          .toList();

      final destination = status.destinationPosition;

      final destinationName =
          status.destinationName ??
          widget.session.destination ??
          'your destination';

      final guidance = _buildGuidance(status);

      setState(() {
        _routePoints = route;

        _destinationPosition = destination == null
            ? null
            : Offset(
                destination.x * FloorMapPainter.floorSize.width,
                destination.y * FloorMapPainter.floorSize.height,
              );

        if (status.destinationReached) {
          _destinationReached = true;
          _navigationMessage = 'You have arrived at $destinationName';
        } else {
          _destinationReached = false;
          _navigationMessage = guidance;
        }
      });

      widget.session.updateRoute(
        points: _routePoints,
        destinationPosition: _destinationPosition,
      );

      if (!_startingLocationAnnounced &&
          _currentLocation != null &&
          !status.destinationReached) {
        _startingLocationAnnounced = true;

        final message =
            'You are currently at $_currentLocation. '
            'You are facing $_facingDirection. '
            'Your destination is $destinationName. '
            '$guidance';

        _lastAnnouncedGuidance = guidance;

        await _announce(message);
      }

      if (status.destinationReached) {
        widget.session.updateInstruction(
          NavigationInstruction(
            text: 'You have arrived!',
            landmark: destinationName,
            distance: 'Destination reached',
          ),
        );

        if (!_arrivalAnnounced) {
          _arrivalAnnounced = true;

          await _announce(
            'You have arrived at $destinationName. '
            'Your destination has been reached.',
          );
        }

        return;
      }

      if (wasOffRoute) {
        await _announce(
          'You have moved away from the suggested path. '
          'I am updating your route. Follow the newly highlighted path.',
        );

        _lastAnnouncedGuidance = guidance;
      } else if (_startingLocationAnnounced &&
          guidance != _lastAnnouncedGuidance) {
        _lastAnnouncedGuidance = guidance;
        await _announce(guidance);
      }

      widget.session.updateInstruction(
        NavigationInstruction(
          text: guidance,
          landmark: 'Towards $destinationName',
          distance: status.routeDistance > 0
              ? '${status.routeDistance.round()} map units remaining'
              : 'Route active',
        ),
      );
    } catch (error) {
      debugPrint('Navigation status error: $error');
    }
  }

  // ------------------------------------------------------------
  // CLEANUP
  // ------------------------------------------------------------

  @override
  void dispose() {
    positionTimer?.cancel();
    widget.session.removeListener(_handleSessionChanged);
    super.dispose();
  }

  // ------------------------------------------------------------
  // UI
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                  child: Column(
                    children: [
                      _NavigationInstructionCard(
                        instruction: widget.session.instruction,
                        destination: widget.session.destination,
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Location: ${_currentLocation ?? "Waiting for location"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF263545),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            'Facing: $_facingDirection',
                            style: const TextStyle(
                              color: Color(0xFF1769D2),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (_destinationReached) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE5F7EB),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _navigationMessage,
                                  style: const TextStyle(
                                    color: Color(0xFF176B35),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: RepaintBoundary(
                        child: TweenAnimationBuilder<Offset>(
                          tween: Tween<Offset>(
                            begin: userPosition,
                            end: userPosition,
                          ),
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          builder: (context, animatedPosition, child) {
                            return CustomPaint(
                              painter: FloorMapPainter(
                                userPosition: Offset(
                                  animatedPosition.dx *
                                      FloorMapPainter.floorSize.width,
                                  animatedPosition.dy *
                                      FloorMapPainter.floorSize.height,
                                ),
                                heading: _heading,
                                routePoints: _routePoints,
                                destinationPosition: _destinationPosition,
                                followUser: true,
                                zoom: 2.0,
                              ),
                              child: const SizedBox.expand(),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: _MovementControls(
                    manualMode: _manualMode,
                    moving: _isMovingManually,
                    facing: _facingDirection,
                    onMove: _moveUser,
                    onRotateLeft: _rotateLeft,
                    onRotateRight: _rotateRight,
                    onUseBle: _switchToBle,
                    onWhereAmI: _tellIrisLocation,
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                  child: _NavigationControls(
                    state: widget.session.assistantState,
                    muted: widget.session.isMuted,
                    onMicrophonePressed:
                        widget.onMicrophonePressed == null
                            ? null
                            : () => widget.onMicrophonePressed!(
                                  widget.session,
                                ),
                    onMuteChanged: (muted) {
                      widget.session.setMuted(muted);
                      widget.onMuteChanged?.call(muted);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// MOVEMENT AND FACING CONTROLS
// ------------------------------------------------------------

class _MovementControls extends StatelessWidget {
  const _MovementControls({
    required this.manualMode,
    required this.moving,
    required this.facing,
    required this.onMove,
    required this.onRotateLeft,
    required this.onRotateRight,
    required this.onUseBle,
    required this.onWhereAmI,
  });

  final bool manualMode;
  final bool moving;
  final String facing;
  final void Function(double dx, double dy) onMove;
  final VoidCallback onRotateLeft;
  final VoidCallback onRotateRight;
  final VoidCallback onUseBle;
  final VoidCallback onWhereAmI;

  Widget _arrowButton(
    IconData icon,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      width: 46,
      height: 42,
      child: ElevatedButton(
        onPressed: moving ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1769D2),
          foregroundColor: Colors.white,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        child: Icon(icon, size: 24),
      ),
    );
  }

  Widget _smallControl(
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) {
    return Expanded(
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(
          label,
          style: const TextStyle(fontSize: 10),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1412366B),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'POSITION CONTROL  •  FACING ${facing.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263545),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onWhereAmI,
                icon: const Icon(Icons.my_location, size: 16),
                label: const Text(
                  'Where am I?',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _arrowButton(
                    Icons.keyboard_arrow_up_rounded,
                    () => onMove(0, -_FloorMapScreenState._movementStep),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _arrowButton(
                        Icons.keyboard_arrow_left_rounded,
                        () => onMove(
                          -_FloorMapScreenState._movementStep,
                          0,
                        ),
                      ),
                      const SizedBox(width: 4),
                      _arrowButton(
                        Icons.keyboard_arrow_down_rounded,
                        () => onMove(
                          0,
                          _FloorMapScreenState._movementStep,
                        ),
                      ),
                      const SizedBox(width: 4),
                      _arrowButton(
                        Icons.keyboard_arrow_right_rounded,
                        () => onMove(
                          _FloorMapScreenState._movementStep,
                          0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    const Text(
                      'ROTATE WITHOUT MOVING',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF263545),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        _smallControl(
                          Icons.rotate_left,
                          'Left',
                          onRotateLeft,
                        ),
                        const SizedBox(width: 5),
                        _smallControl(
                          Icons.rotate_right,
                          'Right',
                          onRotateRight,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      moving
                          ? 'Moving...'
                          : manualMode
                              ? 'Manual mode active'
                              : 'Arrow keys move and face',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black54,
                      ),
                    ),
                    if (manualMode)
                      SizedBox(
                        height: 28,
                        child: TextButton.icon(
                          onPressed: moving ? null : onUseBle,
                          icon: const Icon(Icons.bluetooth, size: 14),
                          label: const Text(
                            'Use BLE',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// NAVIGATION INSTRUCTION CARD
// ------------------------------------------------------------

class _NavigationInstructionCard extends StatelessWidget {
  const _NavigationInstructionCard({
    required this.instruction,
    required this.destination,
  });

  final NavigationInstruction? instruction;
  final String? destination;

  @override
  Widget build(BuildContext context) {
    final title = instruction?.text ?? 'Directions will appear here';

    final landmark = instruction?.landmark ??
        (destination == null
            ? 'Waiting for route details'
            : 'To $destination');

    final distance = instruction?.distance ?? '—';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1769D2),
            Color(0xFF124A9D),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2512366B),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.navigation_rounded,
            size: 40,
            color: Color(0xFFFFD54A),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  landmark,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  distance,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// IRIS CONTROLS
// ------------------------------------------------------------

class _NavigationControls extends StatelessWidget {
  const _NavigationControls({
    required this.state,
    required this.muted,
    required this.onMicrophonePressed,
    required this.onMuteChanged,
  });

  final AssistantVisualState state;
  final bool muted;
  final VoidCallback? onMicrophonePressed;
  final ValueChanged<bool> onMuteChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1412366B),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => onMuteChanged(!muted),
            tooltip: muted ? 'Unmute microphone' : 'Mute microphone',
            icon: Icon(
              muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              color: const Color(0xFF12366B),
            ),
            iconSize: 27,
          ),
          const Spacer(),
          AssistantMicrophoneButton(
            state: state,
            muted: muted,
            size: 64,
            onPressed: onMicrophonePressed,
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}
