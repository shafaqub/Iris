
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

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
  final Offset? userPosition;
  final double heading;
  final bool followUser;
  final double zoom;

  // Route coordinates must use the 1600 x 1000 floor coordinate system.
  final List<Offset> routePoints;
  final Offset? destinationPosition;

  FloorMapPainter({
    this.userPosition,
    this.heading = 0,
    this.followUser = false,
    this.zoom = 1,
    this.routePoints = const [],
    this.destinationPosition,
  });

  static const Size floorSize = Size(1600, 1000);

  static const List<FloorRoom> rooms = [
    FloorRoom('LAB', 'COMPUTER LAB', Rect.fromLTWH(80, 100, 250, 305)),
    FloorRoom('LC304', 'LC 304', Rect.fromLTWH(380, 100, 205, 305)),
    FloorRoom('LC305', 'LC 305', Rect.fromLTWH(620, 100, 205, 305)),
    FloorRoom('LC306', 'LC 306', Rect.fromLTWH(860, 100, 205, 305)),
    FloorRoom('LC307', 'LC 307', Rect.fromLTWH(1100, 100, 205, 305)),
    FloorRoom('LC308', 'LC 308', Rect.fromLTWH(1340, 100, 205, 305)),
    FloorRoom('WASHROOM', 'WASHROOM', Rect.fromLTWH(250, 585, 270, 190)),
    FloorRoom('LIFT', 'LIFT', Rect.fromLTWH(680, 585, 240, 190)),
    FloorRoom('STAIRS', 'STAIRS', Rect.fromLTWH(1120, 585, 270, 190)),
  ];

  static const Rect corridor = Rect.fromLTWH(65, 405, 1470, 180);

  static const List<FloorDoor> doorConnections = [
    FloorDoor(
      id: 'D01',
      position: Offset(205, 405),
      roomId: 'LAB',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.bottom,
    ),
    FloorDoor(
      id: 'D02',
      position: Offset(482, 405),
      roomId: 'LC304',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.bottom,
    ),
    FloorDoor(
      id: 'D03',
      position: Offset(722, 405),
      roomId: 'LC305',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.bottom,
    ),
    FloorDoor(
      id: 'D04',
      position: Offset(962, 405),
      roomId: 'LC306',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.bottom,
    ),
    FloorDoor(
      id: 'D05',
      position: Offset(1202, 405),
      roomId: 'LC307',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.bottom,
    ),
    FloorDoor(
      id: 'D06',
      position: Offset(1442, 405),
      roomId: 'LC308',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.bottom,
    ),
    FloorDoor(
      id: 'D07',
      position: Offset(385, 585),
      roomId: 'WASHROOM',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.top,
    ),
    FloorDoor(
      id: 'D08',
      position: Offset(800, 585),
      roomId: 'LIFT',
      corridorId: 'MAIN_CORRIDOR',
      width: 55,
      side: DoorSide.top,
    ),
  ];

  static const Color backgroundColor = Color(0xFFF4F0E6);
  static const Color wallColor = Color(0xFF263545);
  static const Color roomColor = Color(0xFFFAF8F2);
  static const Color doorColor = Color(0xFFB65F68);
  static const Color routeColor = Color(0xFF1677FF);
  static const Color destinationColor = Color(0xFF16A34A);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(backgroundColor, BlendMode.src);

    final scaleX = size.width / floorSize.width;
    final scaleY = size.height / floorSize.height;
    final scale = math.min(scaleX, scaleY);

    canvas.save();

    if (followUser && userPosition != null) {
      final center = Offset(size.width / 2, size.height / 2);

      canvas.translate(center.dx, center.dy);
      canvas.scale(scale * zoom);
      canvas.translate(-userPosition!.dx, -userPosition!.dy);
    } else {
      final offsetX = (size.width - floorSize.width * scale) / 2;
      final offsetY = (size.height - floorSize.height * scale) / 2;

      canvas.translate(offsetX, offsetY);
      canvas.scale(scale);
    }

    _drawFloor(canvas);
    _drawRoute(canvas);
    _drawDestination(canvas);
    _drawUser(canvas);

    canvas.restore();
  }

  void _drawFloor(Canvas canvas) {
    final wallPaint = Paint()
      ..color = wallColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = roomColor
      ..style = PaintingStyle.fill;

    canvas.drawRect(
      const Rect.fromLTWH(45, 55, 1510, 850),
      wallPaint,
    );

    canvas.drawRect(corridor, fillPaint);

    for (final room in rooms) {
      canvas.drawRect(room.bounds, fillPaint);
      canvas.drawRect(room.bounds, wallPaint);
      _drawRoomLabel(canvas, room);
    }

    for (final door in doorConnections) {
      _drawDoor(canvas, door);
    }

    _drawStairs(canvas);
    _drawLift(canvas);

    _drawText(
      canvas,
      'MAIN CORRIDOR',
      const Offset(800, 500),
      25,
      wallColor,
    );
  }

  void _drawRoute(Canvas canvas) {
    if (routePoints.length < 2) return;

    final path = Path()
      ..moveTo(routePoints.first.dx, routePoints.first.dy);

    for (int i = 1; i < routePoints.length; i++) {
      path.lineTo(routePoints[i].dx, routePoints[i].dy);
    }

    // Soft outer glow.
    final glowPaint = Paint()
      ..color = routeColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, glowPaint);

    // Main route line.
    final routePaint = Paint()
      ..color = routeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, routePaint);

    // Small route waypoint dots.
    final waypointPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    for (int i = 1; i < routePoints.length - 1; i++) {
      canvas.drawCircle(routePoints[i], 7, waypointPaint);
    }
  }

  void _drawDestination(Canvas canvas) {
    if (destinationPosition == null) return;

    final point = destinationPosition!;

    canvas.drawCircle(
      point,
      27,
      Paint()..color = destinationColor.withValues(alpha: 0.18),
    );

    canvas.drawCircle(
      point,
      17,
      Paint()..color = destinationColor,
    );

    canvas.drawCircle(
      point,
      7,
      Paint()..color = Colors.white,
    );

    _drawText(
      canvas,
      'DESTINATION',
      Offset(point.dx, point.dy - 39),
      15,
      destinationColor,
    );
  }

  void _drawRoomLabel(Canvas canvas, FloorRoom room) {
    final center = room.bounds.center;

    _drawText(
      canvas,
      room.name,
      Offset(center.dx, center.dy - 8),
      22,
      wallColor,
    );
  }

  void _drawDoor(Canvas canvas, FloorDoor door) {
    final p = door.position;

    final gapPaint = Paint()
      ..color = roomColor
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.square;

    final leafPaint = Paint()
      ..color = doorColor
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    switch (door.side) {
      case DoorSide.top:
      case DoorSide.bottom:
        canvas.drawLine(
          Offset(p.dx - door.width / 2, p.dy),
          Offset(p.dx + door.width / 2, p.dy),
          gapPaint,
        );
        canvas.drawLine(
          p,
          Offset(p.dx + door.width / 2, p.dy),
          leafPaint,
        );
      case DoorSide.left:
      case DoorSide.right:
        canvas.drawLine(
          Offset(p.dx, p.dy - door.width / 2),
          Offset(p.dx, p.dy + door.width / 2),
          gapPaint,
        );
        canvas.drawLine(
          p,
          Offset(p.dx, p.dy + door.width / 2),
          leafPaint,
        );
    }
  }

  void _drawStairs(Canvas canvas) {
    final paint = Paint()
      ..color = wallColor
      ..strokeWidth = 5;

    for (int i = 0; i < 7; i++) {
      final y = 735.0 + i * 17;

      canvas.drawLine(
        Offset(1170, y),
        Offset(1340, y),
        paint,
      );
    }
  }

  void _drawLift(Canvas canvas) {
    final paint = Paint()
      ..color = wallColor
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;

    canvas.drawRect(
      const Rect.fromLTWH(745, 735, 110, 85),
      paint,
    );

    canvas.drawLine(
      const Offset(800, 735),
      const Offset(800, 820),
      paint,
    );
  }

  void _drawUser(Canvas canvas) {
    if (userPosition == null) return;

    final point = userPosition!;

    canvas.drawCircle(
      point,
      34,
      Paint()..color = const Color(0x443B82F6),
    );

    canvas.drawCircle(
      point,
      17,
      Paint()..color = const Color(0xFF2563EB),
    );

    canvas.save();
    canvas.translate(point.dx, point.dy);
    canvas.rotate(heading);

    final arrow = Path()
      ..moveTo(0, -29)
      ..lineTo(-12, 13)
      ..lineTo(0, 7)
      ..lineTo(12, 13)
      ..close();

    canvas.drawPath(
      arrow,
      Paint()..color = Colors.white,
    );

    canvas.restore();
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
    )..layout();

    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant FloorMapPainter oldDelegate) {
    return oldDelegate.userPosition != userPosition ||
        oldDelegate.heading != heading ||
        oldDelegate.followUser != followUser ||
        oldDelegate.zoom != zoom ||
        oldDelegate.destinationPosition != destinationPosition ||
        !listEquals(oldDelegate.routePoints, routePoints);
  }
}
