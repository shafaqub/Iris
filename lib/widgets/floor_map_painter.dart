
import 'dart:math' as math;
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
  final Offset? userPosition;
  final double heading;
  final bool followUser;
  final double zoom;

  FloorMapPainter({
    this.userPosition,
    this.heading = 0,
    this.followUser = false,
    this.zoom = 1,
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

  static const Rect corridor =
      Rect.fromLTWH(65, 405, 1470, 180);

  // Door positions are measured in the same coordinate system as the floor.
  // These coordinates can later be used directly by the routing algorithm.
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

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(backgroundColor, BlendMode.src);

    final scaleX = size.width / floorSize.width;
    final scaleY = size.height / floorSize.height;
    final scale = math.min(scaleX, scaleY);

    canvas.save();

    if (followUser && userPosition != null) {
      final center = Offset(
        size.width / 2,
        size.height / 2,
      );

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

    // Floor boundary.
    canvas.drawRect(
      const Rect.fromLTWH(45, 55, 1510, 850),
      wallPaint,
    );

    // Main corridor.
    canvas.drawRect(corridor, fillPaint);

    // Rooms.
    for (final room in rooms) {
      canvas.drawRect(room.bounds, fillPaint);
      canvas.drawRect(room.bounds, wallPaint);
      _drawRoomLabel(canvas, room);
    }

    // Doors are cut into the walls and drawn individually.
    for (final door in doorConnections) {
      _drawDoor(canvas, door);
    }

    // Stairs: simple architectural lines, no door.
    _drawStairs(canvas);

    // Lift interior.
    _drawLift(canvas);

    // Main corridor label.
    _drawText(
      canvas,
      'MAIN CORRIDOR',
      const Offset(800, 500),
      25,
      wallColor,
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

    // Clear the wall at the doorway.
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

    // Small door ID.
    _drawText(
      canvas,
      door.id,
      Offset(p.dx, p.dy + (door.side == DoorSide.bottom ? 23 : -23)),
      13,
      doorColor,
    );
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

    final halo = Paint()
      ..color = const Color(0x443B82F6);

    final marker = Paint()
      ..color = const Color(0xFF2563EB);

    canvas.drawCircle(point, 30, halo);
    canvas.drawCircle(point, 13, marker);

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
        oldDelegate.zoom != zoom;
  }
}
