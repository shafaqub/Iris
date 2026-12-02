import 'dart:async';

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
    super.key,
  });

  final NavigationSession session;
  final ValueChanged<NavigationSession>? onMicrophonePressed;
  final ValueChanged<bool>? onMuteChanged;

  @override
  State<FloorMapScreen> createState() => _FloorMapScreenState();
}

class _FloorMapScreenState extends State<FloorMapScreen> {
  final PositionService positionService = PositionService();
  Timer? positionTimer;
  Offset userPosition = const Offset(0.15, 0.82);

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_handleSessionChanged);
    startTracking();
  }

  @override
  void didUpdateWidget(covariant FloorMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_handleSessionChanged);
      widget.session.addListener(_handleSessionChanged);
    }
  }

  void _handleSessionChanged() {
    if (mounted) setState(() {});
  }

  void startTracking() {
    updatePosition();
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

  @override
  void dispose() {
    positionTimer?.cancel();
    widget.session.removeListener(_handleSessionChanged);
    super.dispose();
  }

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
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: _NavigationInstructionCard(
                    instruction: widget.session.instruction,
                    destination: widget.session.destination,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: FloorMapPainter(
                            userPosition: userPosition,
                            routePoints: widget.session.routePoints,
                            destinationPosition:
                                widget.session.destinationPosition,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                  child: _NavigationControls(
                    state: widget.session.assistantState,
                    muted: widget.session.isMuted,
                    onMicrophonePressed: widget.onMicrophonePressed == null
                        ? null
                        : () => widget.onMicrophonePressed!(widget.session),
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
    final landmark =
        instruction?.landmark ??
        (destination == null ? 'Waiting for route details' : 'To $destination');
    final distance = instruction?.distance ?? '—';
    final remainingTime = instruction?.remainingTime;

    return Semantics(
      container: true,
      label: [
        title,
        landmark,
        if (instruction?.distance != null) 'Distance $distance',
        if (remainingTime != null) 'Estimated time $remainingTime',
      ].join('. '),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1769D2), Color(0xFF124A9D)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2512366B),
              blurRadius: 16,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.navigation_rounded,
              size: 46,
              color: Color(0xFFFFD54A),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    landmark,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      const Icon(
                        Icons.straighten_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        distance,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (remainingTime != null) ...[
                        const SizedBox(width: 18),
                        const Icon(
                          Icons.schedule_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          remainingTime,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1412366B),
            blurRadius: 18,
            offset: Offset(0, 5),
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
            iconSize: 28,
          ),
          const Spacer(),
          AssistantMicrophoneButton(
            state: state,
            muted: muted,
            size: 72,
            onPressed: onMicrophonePressed,
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}
