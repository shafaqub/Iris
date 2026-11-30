import 'package:flutter/material.dart';

import 'floor_map_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _navy = Color(0xFF263545);
  static const _paper = Color(0xFFF4F0E6);

  void _startMap(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FloorMapScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _navy,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.explore_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'INDOOR NAVIGATION',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: _navy,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Text(
                    'Find your way\ninside.',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: _navy,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Open the live floor map to see your location and '
                    'nearby navigation beacons.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: _navy.withValues(alpha: 0.72),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),
                  _MapPreview(navy: _navy),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: FilledButton.icon(
                      onPressed: () => _startMap(context),
                      icon: const Icon(Icons.navigation_rounded),
                      label: const Text('Start map'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text(
                      'Your position updates while the map is open',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _navy.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.navy});

  final Color navy;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE0DDD5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x16000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 1.35,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(color: const Color(0xFFF4F0E6)),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PreviewGridPainter(
                        color: const Color(0xFFE6E1D6),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: navy, width: 5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: constraints.maxWidth * 0.10,
                    top: constraints.maxHeight * 0.12,
                    width: constraints.maxWidth * 0.30,
                    height: constraints.maxHeight * 0.28,
                    child: _Room(color: const Color(0xFFE4EFFD), navy: navy),
                  ),
                  Positioned(
                    right: constraints.maxWidth * 0.10,
                    top: constraints.maxHeight * 0.12,
                    width: constraints.maxWidth * 0.27,
                    height: constraints.maxHeight * 0.28,
                    child: _Room(color: const Color(0xFFC9CDCF), navy: navy),
                  ),
                  Positioned(
                    right: constraints.maxWidth * 0.10,
                    bottom: constraints.maxHeight * 0.12,
                    width: constraints.maxWidth * 0.27,
                    height: constraints.maxHeight * 0.28,
                    child: _Room(color: const Color(0xFFE1EFFA), navy: navy),
                  ),
                  Positioned(
                    left: constraints.maxWidth * 0.47,
                    top: constraints.maxHeight * 0.45,
                    child: Icon(
                      Icons.local_florist_rounded,
                      color: navy,
                      size: 18,
                    ),
                  ),
                  Positioned(
                    left: constraints.maxWidth * 0.42,
                    top: constraints.maxHeight * 0.58,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Color(0x443B82F6), blurRadius: 8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 22,
                    bottom: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'LIVE FLOOR MAP',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: navy,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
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

class _Room extends StatelessWidget {
  const _Room({required this.color, required this.navy});

  final Color color;
  final Color navy;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: navy, width: 2),
      ),
    );
  }
}

class _PreviewGridPainter extends CustomPainter {
  const _PreviewGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const spacing = 18.0;
    for (var x = 0.0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PreviewGridPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
