import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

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

  StreamSubscription<double>? headingSubscription;

  Offset userPosition = const Offset(0.15, 0.82);

  double heading = 0;

  BeaconLocation? selectedDestination;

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
    // Start phone compass
    headingService.start();

    headingSubscription = headingService.headingStream.listen((newHeading) {
      if (!mounted) {
        return;
      }

      setState(() {
        heading = newHeading;
      });
    });

    // Get position immediately
    updatePosition();

    // Keep asking backend for new position
    positionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      updatePosition();
    });
  }

  Future<void> updatePosition() async {
    final position = await positionService.getPosition();

    if (position == null || !mounted) {
      return;
    }

    setState(() {
      userPosition = Offset(position.x, position.y);
    });

    debugPrint(
      'Flutter position: '
      '${position.location} '
      '${position.x}, ${position.y}',
    );
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomPaint(
              painter: FloorMapPainter(
                userPosition: userPosition,
                heading: heading,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          SafeArea(
            top: false,
            child: _NavigationPanel(
              destinations: destinations,
              selectedDestination: selectedDestination,
              userPosition: userPosition,
              heading: heading,
              onDestinationSelected: selectDestination,
              onCancel: cancelNavigation,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationPanel extends StatelessWidget {
  const _NavigationPanel({
    required this.destinations,
    required this.selectedDestination,
    required this.userPosition,
    required this.heading,
    required this.onDestinationSelected,
    required this.onCancel,
  });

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
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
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
              for (final destination in destinations) ...[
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGuidance(BuildContext context, BeaconLocation destination) {
    final deltaX = destination.x - userPosition.dx;
    final deltaY = destination.y - userPosition.dy;
    final distance = math.sqrt(deltaX * deltaX + deltaY * deltaY);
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
