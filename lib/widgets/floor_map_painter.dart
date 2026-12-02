// import 'dart:math' as math;

// import 'package:flutter/material.dart';

// import '../data/floor_plan.dart';

// class FloorMapPainter extends CustomPainter {
//   final Offset userPosition;

//   FloorMapPainter({required this.userPosition});

//   static const _wallColor = Color(0xFF16365C);
//   static const _corridorColor = Color(0xFFFAF9F5);
//   static const _roomNames = [
//     'Washroom',
//     'Stairs',
//     'Lift',
//     'LC 304',
//     'LC 305',
//     'LC 306',
//     'LC 307',
//     'LC 308',
//   ];
//   static const _roomColors = [
//     Color(0xFFE7F1FB),
//     Color(0xFFEDF4E5),
//     Color(0xFFF0EAFE),
//     Color(0xFFFFF3D8),
//     Color(0xFFFFF3D8),
//     Color(0xFFFFF3D8),
//     Color(0xFFFFF3D8),
//     Color(0xFFFFF3D8),
//   ];

//   @override
//   void paint(Canvas canvas, Size size) {
//     canvas.drawColor(const Color(0xFFF4F0E6), BlendMode.src);

//     final unit = (size.width / 667).clamp(0.55, 1.35).toDouble();
//     final mapWidth = math.max(0.0, size.width - 36 * unit);
//     final mapHeight = math
//         .min(math.max(0.0, size.height - 16 * unit), mapWidth * 1.18)
//         .toDouble();
//     final mapTop = math
//         .max(8 * unit, (size.height - mapHeight) / 2)
//         .toDouble();
//     final mapRect = Rect.fromLTWH(
//       (size.width - mapWidth) / 2,
//       mapTop,
//       mapWidth,
//       mapHeight,
//     );

//     final wallWidth = 5 * unit;
//     final wallLine = Paint()
//       ..color = _wallColor
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = wallWidth
//       ..strokeCap = StrokeCap.square;
//     final doorLine = Paint()
//       ..color = _wallColor
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 1.8 * unit
//       ..strokeCap = StrokeCap.round;

//     canvas.drawRRect(
//       RRect.fromRectAndRadius(mapRect, Radius.circular(4 * unit)),
//       Paint()..color = _wallColor,
//     );

//     final plan = mapRect.deflate(wallWidth);
//     final leftWallX = plan.left + plan.width * 0.42;
//     final rightWallX = plan.left + plan.width * 0.62;
//     final rowHeight = plan.height / _roomNames.length;
//     final balconyTop = plan.top + rowHeight;
//     final balconyBottom = plan.top + rowHeight * 3;
//     final hallTop = plan.top + rowHeight * 6;
//     final hallDoorCenter = plan.top + rowHeight * 6.5;
//     final balconyDoorCenter = (balconyTop + balconyBottom) / 2;
//     final leftDoorHeight = rowHeight * 0.48;
//     final rightDoorHeight = rowHeight * 0.48;

//     canvas.drawRect(plan, Paint()..color = _corridorColor);

//     for (var index = 0; index < _roomNames.length; index++) {
//       final top = plan.top + rowHeight * index;
//       final bottom = top + rowHeight;
//       canvas.drawRect(
//         Rect.fromLTRB(plan.left, top, leftWallX, bottom),
//         Paint()..color = _roomColors[index],
//       );
//     }

//     final corridorWalkway = Rect.fromLTRB(
//       leftWallX,
//       plan.top,
//       rightWallX,
//       plan.bottom,
//     );
//     canvas.drawRect(corridorWalkway, Paint()..color = _corridorColor);
//     _drawGrid(canvas, corridorWalkway, unit);

//     canvas.drawRect(
//       Rect.fromLTRB(rightWallX, plan.top, plan.right, plan.bottom),
//       Paint()..color = const Color(0xFFF1F4F7),
//     );
//     canvas.drawRect(
//       Rect.fromLTRB(rightWallX, balconyTop, plan.right, balconyBottom),
//       Paint()..color = const Color(0xFFE7F2FC),
//     );
//     canvas.drawRect(
//       Rect.fromLTRB(rightWallX, hallTop, plan.right, plan.bottom),
//       Paint()..color = const Color(0xFFF0EAFE),
//     );

//     final leftDoorCenters = List<double>.generate(
//       _roomNames.length,
//       (index) => plan.top + rowHeight * (index + 0.5),
//     );
//     _drawVerticalWallWithDoors(
//       canvas,
//       leftWallX,
//       plan.top,
//       plan.bottom,
//       leftDoorCenters,
//       leftDoorHeight,
//       wallLine,
//     );
//     _drawVerticalWallWithDoors(
//       canvas,
//       rightWallX,
//       plan.top,
//       plan.bottom,
//       [balconyDoorCenter, hallDoorCenter],
//       rightDoorHeight,
//       wallLine,
//     );

//     canvas.drawLine(
//       Offset(plan.left, plan.top),
//       Offset(plan.left, plan.bottom),
//       wallLine,
//     );
//     canvas.drawLine(
//       Offset(plan.right, plan.top),
//       Offset(plan.right, plan.bottom),
//       wallLine,
//     );
//     canvas.drawLine(
//       Offset(plan.left, plan.top),
//       Offset(plan.right, plan.top),
//       wallLine,
//     );
//     canvas.drawLine(
//       Offset(plan.left, plan.bottom),
//       Offset(plan.right, plan.bottom),
//       wallLine,
//     );

//     for (var index = 1; index < _roomNames.length; index++) {
//       final y = plan.top + rowHeight * index;
//       canvas.drawLine(Offset(plan.left, y), Offset(leftWallX, y), wallLine);
//     }

//     canvas.drawLine(
//       Offset(rightWallX, balconyTop),
//       Offset(plan.right, balconyTop),
//       wallLine,
//     );
//     canvas.drawLine(
//       Offset(rightWallX, balconyBottom),
//       Offset(plan.right, balconyBottom),
//       wallLine,
//     );
//     canvas.drawLine(
//       Offset(rightWallX, hallTop),
//       Offset(plan.right, hallTop),
//       wallLine,
//     );

//     for (final centerY in leftDoorCenters) {
//       _drawVerticalDoor(
//         canvas,
//         leftWallX,
//         centerY,
//         leftDoorHeight,
//         -1,
//         doorLine,
//       );
//     }
//     _drawVerticalDoor(
//       canvas,
//       rightWallX,
//       balconyDoorCenter,
//       rightDoorHeight,
//       1,
//       doorLine,
//     );
//     _drawVerticalDoor(
//       canvas,
//       rightWallX,
//       hallDoorCenter,
//       rightDoorHeight,
//       1,
//       doorLine,
//     );

//     for (var index = 0; index < _roomNames.length; index++) {
//       final center = Offset(
//         plan.left + (leftWallX - plan.left) * (index == 6 ? 0.62 : 0.5),
//         plan.top + rowHeight * (index + 0.5),
//       );
//       _drawRoomLabel(
//         canvas,
//         _roomNames[index],
//         center,
//         unit,
//         width: (leftWallX - plan.left) * 0.86,
//       );
//     }

//     _drawRoomLabel(
//       canvas,
//       'Balcony',
//       Offset(
//         (rightWallX + plan.right) / 2,
//         (balconyTop + balconyBottom) / 2,
//       ),
//       unit,
//       width: (plan.right - rightWallX) * 0.88,
//     );
//     _drawRoomLabel(
//       canvas,
//       'LC Hall',
//       Offset((rightWallX + plan.right) / 2, (hallTop + plan.bottom) / 2),
//       unit,
//       width: (plan.right - rightWallX) * 0.88,
//     );
//     _drawCorridorLabel(
//       canvas,
//       Offset((leftWallX + rightWallX) / 2, (plan.top + plan.bottom) / 2),
//       unit,
//     );

//     final beaconArea = Rect.fromLTRB(
//       mapRect.left + 12 * unit,
//       mapRect.top + 12 * unit,
//       mapRect.right - 12 * unit,
//       mapRect.bottom - 12 * unit,
//     );

//     for (final beacon in beaconLocations) {
//       final beaconPosition = switch (beacon.id) {
//         // Keep the existing beacon anchors relative to the original map area.
//         'BEACON_LAB' => Offset(
//           beaconArea.left + beaconArea.width * 0.3116,
//           beaconArea.top + beaconArea.height * 0.056,
//         ),
//         'BEACON_STAIRS' => Offset(
//           beaconArea.left + beaconArea.width * 0.8592,
//           beaconArea.top + beaconArea.height * 0.056,
//         ),
//         'BEACON_WASHROOM' => Offset(
//           beaconArea.left + beaconArea.width * 0.6912,
//           beaconArea.top + beaconArea.height * 0.8096,
//         ),
//         _ => Offset(
//           mapRect.left + beacon.x * mapRect.width,
//           mapRect.top + beacon.y * mapRect.height,
//         ),
//       };
//       _drawBeacon(canvas, beaconPosition, beacon.name, unit);
//     }

//     final userCenter = Offset(
//       mapRect.left + userPosition.dx * mapRect.width,
//       mapRect.top + userPosition.dy * mapRect.height,
//     );
//     _drawUserPosition(canvas, userCenter, unit);
//   }

//   void _drawGrid(Canvas canvas, Rect rect, double unit) {
//     final gridPaint = Paint()
//       ..color = const Color(0xFFECE9E1)
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 0.7 * unit;
//     final spacing = 74 * unit;

//     for (double x = rect.left + spacing; x < rect.right; x += spacing) {
//       canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);
//     }
//     for (double y = rect.top + spacing; y < rect.bottom; y += spacing) {
//       canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
//     }
//   }

//   void _drawVerticalWallWithDoors(
//     Canvas canvas,
//     double x,
//     double top,
//     double bottom,
//     List<double> doorCenters,
//     double doorHeight,
//     Paint wall,
//   ) {
//     var segmentTop = top;
//     for (final center in doorCenters) {
//       final openingTop = center - doorHeight / 2;
//       final openingBottom = center + doorHeight / 2;
//       if (openingTop > segmentTop) {
//         canvas.drawLine(Offset(x, segmentTop), Offset(x, openingTop), wall);
//       }
//       segmentTop = openingBottom;
//     }
//     if (segmentTop < bottom) {
//       canvas.drawLine(Offset(x, segmentTop), Offset(x, bottom), wall);
//     }
//   }

//   void _drawVerticalDoor(
//     Canvas canvas,
//     double x,
//     double centerY,
//     double openingHeight,
//     int swingDirection,
//     Paint doorLine,
//   ) {
//     final hinge = Offset(x, centerY - openingHeight / 2);
//     final leafLength = openingHeight;
//     final leafEnd = Offset(x + swingDirection * leafLength, hinge.dy);
//     canvas.drawLine(hinge, leafEnd, doorLine);

//     final startAngle = swingDirection < 0 ? math.pi : 0.0;
//     final sweepAngle = swingDirection < 0 ? -math.pi / 2 : math.pi / 2;
//     canvas.drawArc(
//       Rect.fromCircle(center: hinge, radius: leafLength),
//       startAngle,
//       sweepAngle,
//       false,
//       doorLine,
//     );
//   }

//   void _drawRoomLabel(
//     Canvas canvas,
//     String text,
//     Offset center,
//     double unit, {
//     required double width,
//   }) {
//     final maxWidth = math.max(1.0, width - 16 * unit);
//     final painter = TextPainter(
//       text: TextSpan(
//         text: text,
//         style: TextStyle(
//           color: const Color(0xFF102E50),
//           fontSize: (text == 'LC Hall' || text == 'Balcony' ? 20 : 18) * unit,
//           fontWeight: FontWeight.w700,
//           height: 1.05,
//         ),
//       ),
//       textDirection: TextDirection.ltr,
//       textAlign: TextAlign.center,
//       maxLines: 1,
//       ellipsis: '…',
//     )..layout(maxWidth: maxWidth);

//     final labelWidth = math.min(width, painter.width + 16 * unit);
//     final rect = Rect.fromCenter(
//       center: center,
//       width: labelWidth,
//       height: painter.height + 8 * unit,
//     );
//     canvas.drawRRect(
//       RRect.fromRectAndRadius(rect, Radius.circular(7 * unit)),
//       Paint()..color = const Color(0xF9FFFFFF),
//     );
//     canvas.drawRRect(
//       RRect.fromRectAndRadius(rect, Radius.circular(7 * unit)),
//       Paint()
//         ..color = const Color(0xFFB7C3D0)
//         ..style = PaintingStyle.stroke
//         ..strokeWidth = 0.9 * unit,
//     );
//     painter.paint(
//       canvas,
//       Offset(
//         rect.center.dx - painter.width / 2,
//         rect.center.dy - painter.height / 2,
//       ),
//     );
//   }

//   void _drawCorridorLabel(Canvas canvas, Offset center, double unit) {
//     canvas.save();
//     canvas.translate(center.dx, center.dy);
//     canvas.rotate(-math.pi / 2);
//     _drawRoomLabel(canvas, 'Corridor', Offset.zero, unit, width: 112 * unit);
//     canvas.restore();
//   }

//   void _drawWifiDevice(Canvas canvas, Offset center, double unit) {
//     final blue = Paint()..color = const Color(0xFF1677F2);
//     final blueLine = Paint()
//       ..color = const Color(0xFF1677F2)
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 2.4 * unit;

//     canvas.drawArc(
//       Rect.fromCenter(center: center, width: 38 * unit, height: 38 * unit),
//       3.55,
//       2.18,
//       false,
//       blueLine,
//     );
//     canvas.drawArc(
//       Rect.fromCenter(
//         center: Offset(center.dx, center.dy),
//         width: 24 * unit,
//         height: 24 * unit,
//       ),
//       3.55,
//       2.18,
//       false,
//       blueLine,
//     );

//     canvas.drawRRect(
//       RRect.fromRectAndRadius(
//         Rect.fromCenter(
//           center: Offset(center.dx, center.dy + 25 * unit),
//           width: 24 * unit,
//           height: 42 * unit,
//         ),
//         Radius.circular(8 * unit),
//       ),
//       blue,
//     );
//     canvas.drawCircle(
//       Offset(center.dx, center.dy + 18 * unit),
//       3.2 * unit,
//       Paint()..color = Colors.white,
//     );
//   }

//   void _drawBeacon(Canvas canvas, Offset position, String label, double unit) {
//     final beaconNumber = switch (label) {
//       'OUTSIDE' => 'B6',
//       'LAB' => 'B5',
//       'STAIRS' => 'B1',
//       'WASHROOM' => 'B4',
//       'CENTER L' => 'B2',
//       'CENTER R' => 'B3',
//       _ => label,
//     };

//     _drawWifiDevice(
//       canvas,
//       Offset(position.dx, position.dy - 6 * unit),
//       unit * 0.58,
//     );

//     final badgeRect = Rect.fromCenter(
//       center: Offset(position.dx, position.dy + 30 * unit),
//       width: 38 * unit,
//       height: 28 * unit,
//     );
//     canvas.drawRRect(
//       RRect.fromRectAndRadius(badgeRect, Radius.circular(9 * unit)),
//       Paint()
//         ..color = Colors.white
//         ..style = PaintingStyle.fill,
//     );
//     canvas.drawRRect(
//       RRect.fromRectAndRadius(badgeRect, Radius.circular(9 * unit)),
//       Paint()
//         ..color = const Color(0xFFBBC4CC)
//         ..style = PaintingStyle.stroke
//         ..strokeWidth = 1 * unit,
//     );
//     _drawCenteredText(
//       canvas,
//       beaconNumber,
//       badgeRect.center,
//       16 * unit,
//       FontWeight.w800,
//       const Color(0xFF263545),
//     );
//   }

//   void _drawUserPosition(Canvas canvas, Offset position, double unit) {
//     canvas.drawCircle(
//       position,
//       16 * unit,
//       Paint()..color = const Color(0x281677F2),
//     );
//   }

//   void _drawCenteredText(
//     Canvas canvas,
//     String text,
//     Offset center,
//     double fontSize,
//     FontWeight weight,
//     Color color,
//   ) {
//     final painter = TextPainter(
//       text: TextSpan(
//         text: text,
//         style: TextStyle(color: color, fontSize: fontSize, fontWeight: weight),
//       ),
//       textDirection: TextDirection.ltr,
//     );
//     painter.layout();
//     painter.paint(
//       canvas,
//       Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
//     );
//   }

//   @override
//   bool shouldRepaint(covariant FloorMapPainter oldDelegate) {
//     return oldDelegate.userPosition != userPosition;
//   }
// }

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum DoorSide { top, bottom, left, right }

class FloorDoor {
  final String id;
  final Offset position;
  final String roomId;
  final String corridorId;
  final double width;
  final DoorSide side;

  const FloorDoor({
    required this.id,
    required this.position,
    required this.roomId,
    required this.corridorId,
    required this.width,
    required this.side,
  });
}

class FloorRoom {
  final String id;
  final String name;
  final Rect bounds;

  const FloorRoom(this.id, this.name, this.bounds);
}

class FloorMapPainter extends CustomPainter {
  final Offset userPosition;
  final List<Offset> routePoints;
  final Offset? destinationPosition;

  FloorMapPainter({
    required this.userPosition,
    this.routePoints = const [],
    this.destinationPosition,
  });

  // Architectural colour palette.
  static const _backgroundColor = Color(0xFFF1F0EC);
  static const _wallColor = Color(0xFF303943);
  static const _wallHighlight = Color(0xFF69737C);
  static const _corridorColor = Color(0xFFEAE8E2);
  static const _roomColor = Color(0xFFE5E3DD);
  static const _balconyColor = Color(0xFFE3E8E8);
  static const _hallColor = Color(0xFFE5E2E9);
  static const _floorLineColor = Color(0xFFD8D5CE);

  static const _roomNames = [
    'Washroom',
    'Stairs',
    'Lift',
    'LC 304',
    'LC 305',
    'LC 306',
    'LC 307',
    'LC 308',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(_backgroundColor, BlendMode.src);

    if (size.width <= 0 || size.height <= 0) return;

    // Preserve the existing phone-friendly map dimensions.
    final unit = (size.width / 420).clamp(0.72, 1.25).toDouble();
    final mapWidth = math.max(0.0, size.width - 30 * unit);
    final availableHeight = math.max(0.0, size.height - 24 * unit);
    final mapHeight = math.min(availableHeight, mapWidth * 1.18).toDouble();

    if (mapWidth <= 0 || mapHeight <= 0) return;

    final mapRect = Rect.fromLTWH(
      (size.width - mapWidth) / 2,
      (size.height - mapHeight) / 2,
      mapWidth,
      mapHeight,
    );

    final wallWidth = 5.0 * unit;

    final plan = mapRect.deflate(wallWidth / 2);

    // Preserve the original floor-plan geometry.
    final leftWallX = plan.left + plan.width * 0.40;
    final corridorRightX = plan.left + plan.width * 0.62;
    final rowHeight = plan.height / _roomNames.length;

    final balconyTop = plan.top;
    final balconyBottom = plan.top + rowHeight * 3;
    final hallTop = plan.top + rowHeight * 6;

    final balconyDoorCenter = plan.top + rowHeight * 2;
    final hallDoorCenter = plan.top + rowHeight * 6.5;

    final leftDoorCenters = List<double>.generate(
      _roomNames.length,
      (index) => plan.top + rowHeight * (index + 0.5),
    );

    final leftDoorHeight = rowHeight * 0.43;
    final rightDoorHeight = rowHeight * 0.43;

    // ---------------------------------------------------------
    // FLOORING
    // ---------------------------------------------------------

    canvas.drawRect(plan, Paint()..color = _corridorColor);

    // Left-side rooms in their original order.
    for (var index = 0; index < _roomNames.length; index++) {
      final top = plan.top + rowHeight * index;
      final bottom = top + rowHeight;

      final roomRect = Rect.fromLTRB(plan.left, top, leftWallX, bottom);

      canvas.drawRect(roomRect, Paint()..color = _roomColor);

      _drawFloorTiles(canvas, roomRect, unit, spacing: 38);
    }

    // One continuous corridor.
    final corridorRect = Rect.fromLTRB(
      leftWallX,
      plan.top,
      corridorRightX,
      plan.bottom,
    );

    canvas.drawRect(corridorRect, Paint()..color = _corridorColor);

    _drawFloorTiles(canvas, corridorRect, unit, spacing: 42);

    // Balcony: upper-right wing.
    final balconyRect = Rect.fromLTRB(
      corridorRightX,
      balconyTop,
      plan.right,
      balconyBottom,
    );

    canvas.drawRect(balconyRect, Paint()..color = _balconyColor);

    _drawFloorTiles(canvas, balconyRect, unit, spacing: 42);

    // LC Hall: lower-right wing.
    final hallRect = Rect.fromLTRB(
      corridorRightX,
      hallTop,
      plan.right,
      plan.bottom,
    );

    canvas.drawRect(hallRect, Paint()..color = _hallColor);

    _drawFloorTiles(canvas, hallRect, unit, spacing: 42);

    // The middle-right section remains empty.
    // No room, door, label, or additional partition is added
    // opposite LC 304, LC 305, and LC 306.

    // ---------------------------------------------------------
    // WALLS
    // ---------------------------------------------------------

    // Left corridor wall with eight room entrances.
    _drawVerticalWallWithDoors(
      canvas,
      leftWallX,
      plan.top,
      plan.bottom,
      leftDoorCenters,
      leftDoorHeight,
      wallWidth,
      unit,
    );

    // Right corridor wall: only balcony and LC Hall entrances.
    _drawVerticalWallWithDoors(
      canvas,
      corridorRightX,
      plan.top,
      plan.bottom,
      [balconyDoorCenter, hallDoorCenter],
      rightDoorHeight,
      wallWidth,
      unit,
    );

    // Main block outer boundary.
    _drawWallLine(
      canvas,
      Offset(plan.left, plan.top),
      Offset(corridorRightX, plan.top),
      wallWidth,
      unit,
    );

    _drawWallLine(
      canvas,
      Offset(plan.left, plan.bottom),
      Offset(corridorRightX, plan.bottom),
      wallWidth,
      unit,
    );
  }

    _drawWallLine(
      canvas,
      Offset(plan.left, plan.top),
      Offset(plan.left, plan.bottom),
      wallWidth,
      unit,
    );

    // Balcony outer boundary.
    _drawWallLine(
      canvas,
      Offset(corridorRightX, balconyTop),
      Offset(plan.right, balconyTop),
      wallWidth,
      unit,
    );

    _drawWallLine(
      canvas,
      Offset(plan.right, balconyTop),
      Offset(plan.right, balconyBottom),
      wallWidth,
      unit,
    );

    _drawWallLine(
      canvas,
      Offset(corridorRightX, balconyBottom),
      Offset(plan.right, balconyBottom),
      wallWidth,
      unit,
    );

    // LC Hall outer boundary.
    _drawWallLine(
      canvas,
      Offset(corridorRightX, hallTop),
      Offset(plan.right, hallTop),
      wallWidth,
      unit,
    );

    _drawWallLine(
      canvas,
      Offset(plan.right, hallTop),
      Offset(plan.right, plan.bottom),
      wallWidth,
      unit,
    );

    _drawWallLine(
      canvas,
      Offset(corridorRightX, plan.bottom),
      Offset(plan.right, plan.bottom),
      wallWidth,
      unit,
    );

    // Separating walls between the eight left-side rooms.
    for (var index = 1; index < _roomNames.length; index++) {
      final y = plan.top + rowHeight * index;

      _drawWallLine(
        canvas,
        Offset(plan.left, y),
        Offset(leftWallX, y),
        wallWidth,
        unit,
      );
    }

    // ---------------------------------------------------------
    // DOORS
    // ---------------------------------------------------------

    for (final centerY in leftDoorCenters) {
      _drawVerticalDoor(canvas, leftWallX, centerY, leftDoorHeight, -1, unit);
    }

    _drawVerticalDoor(
      canvas,
      corridorRightX,
      balconyDoorCenter,
      rightDoorHeight,
      1,
      unit,
    );

    _drawVerticalDoor(
      canvas,
      corridorRightX,
      hallDoorCenter,
      rightDoorHeight,
      1,
      unit,
    );

    // ---------------------------------------------------------
    // ROOM LABELS
    // ---------------------------------------------------------

    for (var index = 0; index < _roomNames.length; index++) {
      final center = Offset(
        plan.left + (leftWallX - plan.left) * 0.50,
        plan.top + rowHeight * (index + 0.5),
      );

      _drawRoomLabel(
        canvas,
        _roomNames[index],
        center,
        unit,
        width: (leftWallX - plan.left) * 0.90,
      );
    }

    _drawRoomLabel(
      canvas,
      'Balcony',
      Offset(
        (corridorRightX + plan.right) / 2,
        (balconyTop + balconyBottom) / 2,
      ),
      unit,
      width: (plan.right - corridorRightX) * 0.90,
    );

    _drawRoomLabel(
      canvas,
      'LC Hall',
      Offset((corridorRightX + plan.right) / 2, (hallTop + plan.bottom) / 2),
      unit,
      width: (plan.right - corridorRightX) * 0.90,
    );

    _drawCorridorLabel(
      canvas,
      Offset((leftWallX + corridorRightX) / 2, (plan.top + plan.bottom) / 2),
      unit,
    );

    // ---------------------------------------------------------
    // BLE BEACONS
    // Original coordinates and mapping preserved.
    // ---------------------------------------------------------

    final beaconArea = Rect.fromLTRB(
      mapRect.left + 12 * unit,
      mapRect.top + 12 * unit,
      mapRect.right - 12 * unit,
      mapRect.bottom - 12 * unit,
    );

    for (final beacon in beaconLocations) {
      final beaconPosition = switch (beacon.id) {
        'BEACON_LAB' => Offset(
          beaconArea.left + beaconArea.width * 0.3116,
          beaconArea.top + beaconArea.height * 0.056,
        ),
        'BEACON_STAIRS' => Offset(
          beaconArea.left + beaconArea.width * 0.8592,
          beaconArea.top + beaconArea.height * 0.056,
        ),
        'BEACON_WASHROOM' => Offset(
          beaconArea.left + beaconArea.width * 0.6912,
          beaconArea.top + beaconArea.height * 0.8096,
        ),
        _ => Offset(
          mapRect.left + beacon.x * mapRect.width,
          mapRect.top + beacon.y * mapRect.height,
        ),
      };

      _drawBeacon(canvas, beaconPosition, beacon.name, unit);
    }

    if (routePoints.length > 1) {
      final route = Path();
      for (var index = 0; index < routePoints.length; index++) {
        final point = Offset(
          mapRect.left + routePoints[index].dx * mapRect.width,
          mapRect.top + routePoints[index].dy * mapRect.height,
        );
        if (index == 0) {
          route.moveTo(point.dx, point.dy);
        } else {
          route.lineTo(point.dx, point.dy);
        }
      }

      canvas.drawPath(
        route,
        Paint()
          ..color = const Color(0xFF1769D2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * unit
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    if (destinationPosition != null) {
      final destinationCenter = Offset(
        mapRect.left + destinationPosition!.dx * mapRect.width,
        mapRect.top + destinationPosition!.dy * mapRect.height,
      );
      canvas.drawCircle(
        destinationCenter,
        13 * unit,
        Paint()..color = const Color(0xFFFFC928),
      );
      canvas.drawCircle(
        destinationCenter,
        13 * unit,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * unit,
      );
      canvas.drawCircle(
        destinationCenter,
        4 * unit,
        Paint()..color = const Color(0xFF12366B),
      );
    }

    // ---------------------------------------------------------
    // USER POSITION
    // Original calculation and functionality preserved.
    // ---------------------------------------------------------

    final userCenter = Offset(
      mapRect.left + userPosition.dx * mapRect.width,
      mapRect.top + userPosition.dy * mapRect.height,
    );

    _drawUserPosition(canvas, userCenter, unit);
  }

  // -----------------------------------------------------------
  // FLOOR TILE DETAIL
  // -----------------------------------------------------------

  void _drawFloorTiles(
    Canvas canvas,
    Rect rect,
    double unit, {
    required double spacing,
  }) {
    canvas.save();
    canvas.clipRect(rect);

    final tilePaint = Paint()
      ..color = _floorLineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65 * unit;

    final tileSize = spacing * unit;

    for (double x = rect.left + tileSize; x < rect.right; x += tileSize) {
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), tilePaint);
    }

    for (double y = rect.top + tileSize; y < rect.bottom; y += tileSize) {
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), tilePaint);
    }

    canvas.restore();
  }

  // -----------------------------------------------------------
  // ARCHITECTURAL WALLS
  // -----------------------------------------------------------

  void _drawWallLine(
    Canvas canvas,
    Offset start,
    Offset end,
    double wallWidth,
    double unit,
  ) {
    // Soft wall shadow.
    final shadowPaint = Paint()
      ..color = const Color(0x26000000)
      ..strokeWidth = wallWidth + 2 * unit
      ..strokeCap = StrokeCap.square;

    canvas.drawLine(
      Offset(start.dx, start.dy + 1.5 * unit),
      Offset(end.dx, end.dy + 1.5 * unit),
      shadowPaint,
    );

    // Main wall body.
    final wallPaint = Paint()
      ..color = _wallColor
      ..strokeWidth = wallWidth
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawLine(start, end, wallPaint);

    // Fine highlight along the wall.
    final highlightPaint = Paint()
      ..color = _wallHighlight
      ..strokeWidth = 0.8 * unit
      ..strokeCap = StrokeCap.square;

    if ((end.dx - start.dx).abs() > (end.dy - start.dy).abs()) {
      final y = start.dy - wallWidth * 0.27;

      canvas.drawLine(Offset(start.dx, y), Offset(end.dx, y), highlightPaint);
    } else {
      final x = start.dx - wallWidth * 0.27;

      canvas.drawLine(Offset(x, start.dy), Offset(x, end.dy), highlightPaint);
    }
  }

  void _drawVerticalWallWithDoors(
    Canvas canvas,
    double x,
    double top,
    double bottom,
    List<double> doorCenters,
    double doorHeight,
    double wallWidth,
    double unit,
  ) {
    var segmentTop = top;

    for (final center in doorCenters) {
      final openingTop = center - doorHeight / 2;
      final openingBottom = center + doorHeight / 2;

      if (openingTop > segmentTop) {
        _drawWallLine(
          canvas,
          Offset(x, segmentTop),
          Offset(x, openingTop),
          wallWidth,
          unit,
        );
      }

      segmentTop = openingBottom;
    }

    if (segmentTop < bottom) {
      _drawWallLine(
        canvas,
        Offset(x, segmentTop),
        Offset(x, bottom),
        wallWidth,
        unit,
      );
    }
  }

  // -----------------------------------------------------------
  // DOOR LEAVES AND OPENING ARCS
  // -----------------------------------------------------------

  void _drawVerticalDoor(
    Canvas canvas,
    double x,
    double centerY,
    double openingHeight,
    int swingDirection,
    double unit,
  ) {
    final hinge = Offset(x, centerY - openingHeight / 2);

    final leafLength = openingHeight;

    final leafEnd = Offset(x + swingDirection * leafLength, hinge.dy);

    final doorPaint = Paint()
      ..color = const Color(0xFF59636C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * unit
      ..strokeCap = StrokeCap.round;

    // Door leaf.
    canvas.drawLine(hinge, leafEnd, doorPaint);

    // Door opening swing.
    final startAngle = swingDirection < 0 ? math.pi : 0.0;
    final sweepAngle = swingDirection < 0 ? -math.pi / 2 : math.pi / 2;

    canvas.drawArc(
      Rect.fromCircle(center: hinge, radius: leafLength),
      startAngle,
      sweepAngle,
      false,
      doorPaint,
    );
  }

  // -----------------------------------------------------------
  // ROOM LABELS
  // -----------------------------------------------------------

  void _drawRoomLabel(
    Canvas canvas,
    String text,
    Offset center,
    double unit, {
    required double width,
  }) {
    final maxWidth = math.max(1.0, width - 8 * unit);

    final fontSize = (text == 'LC Hall' || text == 'Balcony' ? 17 : 14) * unit;

    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const Color(0xFF303A43),
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.05,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);

    // Text is drawn directly on the floor without a label box.
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  void _drawCorridorLabel(Canvas canvas, Offset center, double unit) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-math.pi / 2);

    _drawRoomLabel(canvas, 'Corridor', Offset.zero, unit, width: 112 * unit);

    canvas.restore();
  }

  // -----------------------------------------------------------
  // BLE BEACON DRAWING
  // -----------------------------------------------------------

  void _drawWifiDevice(Canvas canvas, Offset center, double unit) {
    final blue = Paint()..color = const Color(0xFF1677F2);

    final blueLine = Paint()
      ..color = const Color(0xFF1677F2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * unit;

    canvas.drawArc(
      Rect.fromCenter(center: center, width: 38 * unit, height: 38 * unit),
      3.55,
      2.18,
      false,
      blueLine,
    );

    canvas.drawArc(
      Rect.fromCenter(center: center, width: 24 * unit, height: 24 * unit),
      3.55,
      2.18,
      false,
      blueLine,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 25 * unit),
          width: 24 * unit,
          height: 42 * unit,
        ),
        Radius.circular(8 * unit),
      ),
      blue,
    );

    canvas.drawCircle(
      Offset(center.dx, center.dy + 18 * unit),
      3.2 * unit,
      Paint()..color = Colors.white,
    );
  }

    final marker = Paint()
      ..color = const Color(0xFF2563EB);

    final badgeRect = Rect.fromCenter(
      center: Offset(position.dx, position.dy + 30 * unit),
      width: 38 * unit,
      height: 28 * unit,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, Radius.circular(9 * unit)),
      Paint()..color = Colors.white,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, Radius.circular(9 * unit)),
      Paint()
        ..color = const Color(0xFFBBC4CC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * unit,
    );

    _drawCenteredText(
      canvas,
      beaconNumber,
      badgeRect.center,
      16 * unit,
      FontWeight.w800,
      const Color(0xFF263545),
    );
  }

  // -----------------------------------------------------------
  // USER POSITION
  // -----------------------------------------------------------

  void _drawUserPosition(Canvas canvas, Offset position, double unit) {
    canvas.drawCircle(
      position,
      16 * unit,
      Paint()..color = const Color(0x281677F2),
    );
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    painter.layout();

    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant FloorMapPainter oldDelegate) {
    return oldDelegate.userPosition != userPosition ||
        !listEquals(oldDelegate.routePoints, routePoints) ||
        oldDelegate.destinationPosition != destinationPosition;
  }
}
