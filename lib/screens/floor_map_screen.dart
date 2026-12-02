
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/floor_plan.dart';
import '../services/heading_service.dart';
import '../services/position_service.dart';
import '../widgets/floor_map_painter.dart';

class FloorMapScreen extends StatefulWidget {
  const FloorMapScreen({super.key});

  @override
  State<FloorMapScreen> createState() => _FloorMapScreenState();
}

class _FloorMapScreenState extends State<FloorMapScreen> {
  final PositionService positionService = PositionService();
  final HeadingService headingService = HeadingService();

  Timer? positionTimer;
  String? _nearbyDoorId;

  StreamSubscription<double>? headingSubscription;

  // Normalized map coordinates.
  Offset userPosition = const Offset(0.5, 0.495);

  String signalStatus = 'lost';
  double heading = 0;

  bool keyboardMode = false;
  bool modeRequestQueued = false;

  Future<void> manualQueue = Future.value();

  BeaconLocation? selectedDestination;

  static const double mapWidth = 1600;
  static const double mapHeight = 1000;

  // Movement speed in map pixels per key press.
  static const double movementStep = 14;

  static const double collisionRadius = 12;

  static const _destinationBeaconIds = {
    'BEACON_LAB',
    'BEACON_STAIRS',
    'BEACON_WASHROOM',
  };

  List<BeaconLocation> get destinations => beaconLocations
      .where((beacon) => _destinationBeaconIds.contains(beacon.id))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    startTracking();
  }

  void startTracking() {
    headingService.start();

    headingSubscription = headingService.headingStream.listen((newHeading) {
      if (!mounted) return;

      setState(() {
        heading = newHeading;
      });
    });

    updatePosition();

    positionTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => updatePosition(),
    );
  }

  Future<void> updatePosition() async {
    if (keyboardMode) return;

    final position = await positionService.getPosition();

    if (position == null || !mounted) return;

    // Do not replace the initial map position with the backend's
    // placeholder position before a real detection is received.
    if (position.location == 'Unknown') return;

    if (keyboardMode) return;

    final newPosition = Offset(position.x, position.y);

    setState(() {
      userPosition = newPosition;
      signalStatus = position.signalStatus;
    });

    checkNearbyDoor(newPosition);

    debugPrint(
      'Position: ${position.location} '
      '${position.x}, ${position.y} | '
      'Signal: ${position.signalStatus}',
    );
  }

  // ------------------------------------------------------------
  // POSITION MODES
  // ------------------------------------------------------------

  void enterKeyboardMode() {
    if (keyboardMode) return;

    setState(() {
      keyboardMode = true;
      signalStatus = 'active';
    });

    // Stop BLE polling while keyboard simulation is active.
    // The backend also ignores BLE updates in keyboard mode.
    _queueManualPosition(userPosition);
  }

  Future<void> switchToBleMode() async {
    if (!keyboardMode) return;

    try {
      // Wait for pending manual updates before switching modes.
      await manualQueue;

      await positionService.setPositionMode('ble');

      if (!mounted) return;
      
      setState(() {
        keyboardMode = false;
        modeRequestQueued = false;
        signalStatus = 'lost';
      });

      await updatePosition();
    } catch (e) {
      debugPrint('Could not switch to BLE mode: $e');
    }
  }
  
  void checkNearbyDoor(Offset normalizedPosition) {
    final x = normalizedPosition.dx * mapWidth;
    final y = normalizedPosition.dy * mapHeight;

    final doors = [
      {'id': 'D01', 'name': 'Computer Lab', 'x': 205.0, 'y': 405.0},
      {'id': 'D02', 'name': 'LC304', 'x': 482.0, 'y': 405.0},
      {'id': 'D03', 'name': 'LC305', 'x': 722.0, 'y': 405.0},
      {'id': 'D04', 'name': 'LC306', 'x': 962.0, 'y': 405.0},
      {'id': 'D05', 'name': 'LC307', 'x': 1202.0, 'y': 405.0},
      {'id': 'D06', 'name': 'LC308', 'x': 1442.0, 'y': 405.0},
      {'id': 'D07', 'name': 'Washroom', 'x': 385.0, 'y': 585.0},
      {'id': 'D08', 'name': 'Lift', 'x': 800.0, 'y': 585.0},
    ];

    Map<String, dynamic>? nearestDoor;
    double nearestDistance = double.infinity;

    for (final door in doors) {
      final dx = x - (door['x'] as double);
      final dy = y - (door['y'] as double);

      final distance = math.sqrt(dx * dx + dy * dy);

      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestDoor = door;
      }
    }

    if (nearestDoor != null && nearestDistance <= 30) {
      final doorId = nearestDoor['id'] as String;

      if (_nearbyDoorId != doorId) {
        _nearbyDoorId = doorId;

        debugPrint(
          '🚪 DOOR DETECTED: ${nearestDoor['name']} '
          '(${nearestDoor['id']})',
        );
      }
    } else {
      _nearbyDoorId = null;
    }
  }

  void _queueManualPosition(Offset position) {
    final x = position.dx;
    final y = position.dy;

    manualQueue = manualQueue.then((_) async {
      // Ensure the backend enters keyboard mode before receiving
      // manual coordinates.
      if (!modeRequestQueued) {
        modeRequestQueued = true;
        await positionService.setPositionMode('keyboard');
      }

      await positionService.updateManualPosition(x, y);
    }).catchError((error) {
      debugPrint('Manual position update error: $error');
    });
  }

  // ------------------------------------------------------------
  // COLLISION DETECTION
  // ------------------------------------------------------------

  Rect get corridor => const Rect.fromLTWH(
        65,
        405,
        1470,
        180,
      );

  final Map<String, Rect> roomBounds = const {
    'LAB': Rect.fromLTWH(80, 100, 250, 305),
    'LC304': Rect.fromLTWH(380, 100, 205, 305),
    'LC305': Rect.fromLTWH(620, 100, 205, 305),
    'LC306': Rect.fromLTWH(860, 100, 205, 305),
    'LC307': Rect.fromLTWH(1100, 100, 205, 305),
    'LC308': Rect.fromLTWH(1340, 100, 205, 305),
    'WASHROOM': Rect.fromLTWH(250, 585, 270, 190),
    'LIFT': Rect.fromLTWH(680, 585, 240, 190),
    'STAIRS': Rect.fromLTWH(1120, 585, 270, 190),
  };

  final Map<String, double> upperDoorX = const {
    'LAB': 205,
    'LC304': 482,
    'LC305': 722,
    'LC306': 962,
    'LC307': 1202,
    'LC308': 1442,
  };

  final Map<String, double> lowerDoorX = const {
    'WASHROOM': 385,
    'LIFT': 800,
  };

  bool _insideRect(Offset point, Rect rect) {
    return point.dx >= rect.left &&
        point.dx <= rect.right &&
        point.dy >= rect.top &&
        point.dy <= rect.bottom;
  }

  bool _isWalkable(Offset point) {
    if (_insideRect(point, corridor)) {
      return true;
    }

    for (final room in roomBounds.values) {
      if (_insideRect(point, room)) {
        return true;
      }
    }

    return false;
  }

  bool _crossesDoor(
    Offset from,
    Offset to,
    double boundaryY,
    Map<String, double> doors,
  ) {
    final crossesBoundary =
        (from.dy < boundaryY && to.dy >= boundaryY) ||
        (from.dy > boundaryY && to.dy <= boundaryY);

    if (!crossesBoundary) return true;

    final dy = to.dy - from.dy;

    if (dy.abs() < 0.0001) return true;

    final fraction = (boundaryY - from.dy) / dy;
    final crossingX = from.dx + (to.dx - from.dx) * fraction;

    for (final doorX in doors.values) {
      if ((crossingX - doorX).abs() <= 27.5 + collisionRadius) {
        return true;
      }
    }

    // Stairs intentionally have no door in the floor plan.
    // Treat their corridor-facing side as an open entrance.
    final stairs = roomBounds['STAIRS']!;
    if (crossingX >= stairs.left + collisionRadius &&
        crossingX <= stairs.right - collisionRadius) {
      return true;
    }

    return false;
  }

  bool _canMove(Offset from, Offset to) {
    if (to.dx < 45 || to.dx > 1555 ||
        to.dy < 55 || to.dy > 905) {
      return false;
    }

    if (!_isWalkable(to)) return false;

    // Check upper room/corridor wall.
    if (!_crossesDoor(
      from,
      to,
      405,
      upperDoorX,
    )) {
      return false;
    }

    // Check lower room/corridor wall.
    if (!_crossesDoor(
      from,
      to,
      585,
      lowerDoorX,
    )) {
      return false;
    }

    return true;
  }

  // ------------------------------------------------------------
  // KEYBOARD AND TOUCH MOVEMENT
  // ------------------------------------------------------------

  void _moveBy(int horizontal, int vertical) {
    enterKeyboardMode();

    double dx = horizontal.toDouble();
    double dy = vertical.toDouble();

    if (dx == 0 && dy == 0) return;

    final length = math.sqrt(dx * dx + dy * dy);
    dx /= length;
    dy /= length;

    final current = Offset(
      userPosition.dx * mapWidth,
      userPosition.dy * mapHeight,
    );

    final candidate = Offset(
      current.dx + dx * movementStep,
      current.dy + dy * movementStep,
    );

    Offset next = current;

    if (_canMove(current, candidate)) {
      next = candidate;
    } else {
      // Allow sliding along a wall instead of stopping completely.
      final horizontalOnly = Offset(
        current.dx + dx * movementStep,
        current.dy,
      );

      final verticalOnly = Offset(
        current.dx,
        current.dy + dy * movementStep,
      );

      if (_canMove(current, horizontalOnly)) {
        next = horizontalOnly;
      } else if (_canMove(current, verticalOnly)) {
        next = verticalOnly;
      }
    }

    if (next == current) return;

    final normalized = Offset(
      next.dx / mapWidth,
      next.dy / mapHeight,
    );

    setState(() {
      userPosition = normalized;
      signalStatus = 'active';
    });

    checkNearbyDoor(normalized);

    _queueManualPosition(normalized);
  }

  KeyEventResult _handleKeyEvent(
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowUp) {
      _moveBy(0, -1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _moveBy(0, 1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _moveBy(-1, 0);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      _moveBy(1, 0);
    } else {
      return KeyEventResult.ignored;
    }

    return KeyEventResult.handled;
  }

  // ------------------------------------------------------------
  // DESTINATIONS
  // ------------------------------------------------------------

  void selectDestination(BeaconLocation destination) {
    setState(() {
      selectedDestination = destination;
    });
  }

  void cancelNavigation() {
    setState(() {
      selectedDestination = null;
    });
  }

  @override
  void dispose() {
    positionTimer?.cancel();
    headingSubscription?.cancel();
    headingService.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------
  // UI
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F0E6),
      body: SafeArea(
        child: Focus(
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isPhone = constraints.maxWidth < 600;

              final mapPosition = Offset(
                userPosition.dx * mapWidth,
                userPosition.dy * mapHeight,
              );

              return Column(
                children: [
                  Expanded(
                    child: ClipRect(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: FloorMapPainter(
                                userPosition: mapPosition,
                                heading: heading * math.pi / 180,
                                followUser: isPhone,
                                zoom: isPhone ? 2.6 : 1.0,
                              ),
                            ),
                          ),

                          // Position mode control.
                          Positioned(
                            top: 12,
                            right: 12,
                            child: _ModeButton(
                              keyboardMode: keyboardMode,
                              onPressed: keyboardMode
                                  ? switchToBleMode
                                  : enterKeyboardMode,
                            ),
                          ),

                          // On-screen directional pad.
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: _DirectionPad(
                              onMove: _moveBy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (signalStatus != 'active' && !keyboardMode)
                    const _SignalWarning(),

                  _NavigationPanel(
                    destinations: destinations,
                    selectedDestination: selectedDestination,
                    userPosition: userPosition,
                    heading: heading,
                    signalStatus: signalStatus,
                    onDestinationSelected: selectDestination,
                    onCancel: cancelNavigation,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// POSITION MODE BUTTON
// ------------------------------------------------------------

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.keyboardMode,
    required this.onPressed,
  });

  final bool keyboardMode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                keyboardMode ? Icons.keyboard : Icons.bluetooth,
                size: 18,
                color: const Color(0xFF2563EB),
              ),
              const SizedBox(width: 7),
              Text(
                keyboardMode ? 'Keyboard mode' : 'BLE mode',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// ON-SCREEN DIRECTION PAD
// ------------------------------------------------------------

class _DirectionPad extends StatelessWidget {
  const _DirectionPad({required this.onMove});

  final void Function(int horizontal, int vertical) onMove;

  Widget _directionButton(
    IconData icon,
    int horizontal,
    int vertical,
  ) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onMove(horizontal, vertical),
        child: SizedBox(
          width: 43,
          height: 43,
          child: Icon(
            icon,
            color: const Color(0xFF263545),
            size: 24,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _directionButton(Icons.keyboard_arrow_up, 0, -1),
        const SizedBox(height: 5),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _directionButton(Icons.keyboard_arrow_left, -1, 0),
            const SizedBox(width: 5),
            _directionButton(Icons.keyboard_arrow_down, 0, 1),
            const SizedBox(width: 5),
            _directionButton(Icons.keyboard_arrow_right, 1, 0),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------
// NAVIGATION PANEL
// ------------------------------------------------------------

class _NavigationPanel extends StatelessWidget {
  const _NavigationPanel({
    required this.destinations,
    required this.selectedDestination,
    required this.userPosition,
    required this.heading,
    required this.signalStatus,
    required this.onDestinationSelected,
    required this.onCancel,
  });

  final String signalStatus;
  final List<BeaconLocation> destinations;
  final BeaconLocation? selectedDestination;
  final Offset userPosition;
  final double heading;
  final ValueChanged<BeaconLocation> onDestinationSelected;
  final VoidCallback onCancel;

  static const _navy = Color(0xFF263545);
  static const _blue = Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: selectedDestination == null
          ? _buildDestinationPicker(context)
          : signalStatus != 'active'
              ? _buildSignalLostGuidance(context, selectedDestination!)
              : _buildGuidance(context, selectedDestination!),
    );
  }

  Widget _buildDestinationPicker(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Where do you want to go?',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _navy,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final destination in destinations)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: const Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: _blue,
                    ),
                    label: Text(_destinationName(destination)),
                    onPressed: () => onDestinationSelected(destination),
                    backgroundColor: const Color(0xFFF2F5FA),
                    side: BorderSide.none,
                    labelStyle: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSignalLostGuidance(
    BuildContext context,
    BeaconLocation destination,
  ) {
    return Row(
      children: [
        const Icon(
          Icons.signal_wifi_connected_no_internet_4,
          color: Colors.red,
          size: 34,
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Navigation paused',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'BLE signal lost. Waiting for your position to update.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Cancel navigation',
          onPressed: onCancel,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }

  Widget _buildGuidance(
    BuildContext context,
    BeaconLocation destination,
  ) {
    final deltaX = destination.x - userPosition.dx;
    final deltaY = destination.y - userPosition.dy;

    final distance = math.sqrt(
      deltaX * deltaX + deltaY * deltaY,
    );

    final bearing = math.atan2(deltaX, -deltaY) * 180 / math.pi;
    final relativeBearing = (bearing - heading + 540) % 360 - 180;

    final arrived = distance < 0.04;

    final turn = relativeBearing.abs() < 25
        ? 'Continue straight'
        : relativeBearing > 0
            ? 'Turn right'
            : 'Turn left';

    final instruction = arrived
        ? 'You have arrived'
        : '$turn to ${_destinationName(destination)}';

    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF1FF),
            borderRadius: BorderRadius.circular(16),
          ),
          child: arrived
              ? const Icon(Icons.flag_rounded, color: _blue, size: 30)
              : Transform.rotate(
                  angle: relativeBearing * math.pi / 180,
                  child: const Icon(
                    Icons.navigation_rounded,
                    color: _blue,
                    size: 30,
                  ),
                ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                instruction,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: _navy,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                arrived
                    ? _destinationName(destination)
                    : 'About ${(distance * 100).round()} map units · direct',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _navy.withValues(alpha: 0.7),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Cancel navigation',
          onPressed: onCancel,
          icon: const Icon(Icons.close_rounded),
          style: IconButton.styleFrom(
            foregroundColor: _navy,
            backgroundColor: const Color(0xFFF1F3F5),
          ),
        ),
      ],
    );
  }

  static String _destinationName(BeaconLocation destination) {
    switch (destination.id) {
      case 'BEACON_LAB':
        return 'Computer Lab';
      case 'BEACON_STAIRS':
        return 'Stairs';
      case 'BEACON_WASHROOM':
        return 'Washroom';
      default:
        return destination.name;
    }
  }
}

// ------------------------------------------------------------
// SIGNAL WARNING
// ------------------------------------------------------------

class _SignalWarning extends StatelessWidget {
  const _SignalWarning();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.red),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Signal lost — showing your last known position.',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
