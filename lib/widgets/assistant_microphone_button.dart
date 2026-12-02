import 'package:flutter/material.dart';

import '../models/navigation_session.dart';

class AssistantMicrophoneButton extends StatefulWidget {
  const AssistantMicrophoneButton({
    required this.state,
    required this.onPressed,
    this.muted = false,
    this.size = 104,
    super.key,
  });

  final AssistantVisualState state;
  final bool muted;
  final VoidCallback? onPressed;
  final double size;

  @override
  State<AssistantMicrophoneButton> createState() =>
      _AssistantMicrophoneButtonState();
}

class _AssistantMicrophoneButtonState extends State<AssistantMicrophoneButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  bool get _isInactive => widget.muted;

  @override
  void initState() {
    super.initState();
    _updatePulse();
  }

  @override
  void didUpdateWidget(covariant AssistantMicrophoneButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updatePulse();
  }

  void _updatePulse() {
    if (!widget.muted && widget.state == AssistantVisualState.listening) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.size;
    final color = _isInactive
        ? const Color(0xFF6D7B8D)
        : const Color(0xFF1769D2);
    final stateLabel = widget.muted
        ? 'Microphone muted'
        : switch (widget.state) {
            AssistantVisualState.idle =>
              widget.onPressed == null
                  ? 'Microphone inactive'
                  : 'Microphone ready',
            AssistantVisualState.listening => 'Assistant listening',
            AssistantVisualState.speaking => 'Assistant responding',
          };

    return Semantics(
      button: true,
      enabled: widget.onPressed != null && !widget.muted,
      label: stateLabel,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final glow =
              widget.state == AssistantVisualState.listening && !widget.muted
              ? _pulse.value
              : 0.0;
          return SizedBox(
            width: diameter + 36,
            height: diameter + 36,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: diameter + 30 * glow,
                  height: diameter + 30 * glow,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.08 + glow * 0.08),
                  ),
                ),
                Material(
                  color: color,
                  shape: const CircleBorder(),
                  elevation: 8,
                  shadowColor: color.withValues(alpha: 0.34),
                  child: InkWell(
                    onTap: widget.muted ? null : widget.onPressed,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: diameter,
                      height: diameter,
                      child: Icon(
                        Icons.mic_rounded,
                        size: diameter * 0.43,
                        color: Colors.white,
                        semanticLabel: 'Microphone',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
