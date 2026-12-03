
import 'package:flutter/material.dart';

import '../models/navigation_session.dart';
import '../widgets/assistant_microphone_button.dart';
import 'floor_map_screen.dart';

class VoiceAssistantScreen extends StatefulWidget {
  const VoiceAssistantScreen({
    required this.session,
    this.onMicrophonePressed,
    this.onMuteChanged,
    super.key,
  });

  final NavigationSession session;
  final ValueChanged<NavigationSession>? onMicrophonePressed;
  final ValueChanged<bool>? onMuteChanged;

  @override
  State<VoiceAssistantScreen> createState() =>
      _VoiceAssistantScreenState();
}

class _VoiceAssistantScreenState extends State<VoiceAssistantScreen> {
  static const _navy = Color(0xFF12366B);
  static const _blue = Color(0xFF1769D2);
  static const _yellow = Color(0xFFFFC928);

  bool _openedMap = false;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_handleSessionChanged);
  }

  @override
  void didUpdateWidget(covariant VoiceAssistantScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_handleSessionChanged);
      widget.session.addListener(_handleSessionChanged);
      _openedMap = false;
    }
  }

  void _handleSessionChanged() {
    if (!mounted ||
        !widget.session.isRouteReady ||
        _openedMap) {
      return;
    }

    _openedMap = true;

    Navigator.of(context).pushReplacement<void, void>(
      _fadeRoute(
        FloorMapScreen(
          session: widget.session,
          onMicrophonePressed: widget.onMicrophonePressed,
          onMuteChanged: widget.onMuteChanged,
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.session.removeListener(_handleSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.session,
          builder: (context, _) {
            final session = widget.session;

            final isListening =
                session.assistantState == AssistantVisualState.listening;

            final isSpeaking =
                session.assistantState == AssistantVisualState.speaking;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const _VisionMark(color: _navy),
                          const SizedBox(width: 11),
                          Text(
                            'Vision',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  color: _navy,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const Spacer(),
                          const Icon(
                            Icons.help_outline_rounded,
                            color: _navy,
                          ),
                        ],
                      ),
                      const SizedBox(height: 36),
                      Text(
                        'Where would you\nlike to go?',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              color: _navy,
                              fontWeight: FontWeight.w800,
                              height: 1.12,
                            ),
                      ),
                      const SizedBox(height: 22),
                      _AssistantMessageCard(
                        message: session.assistantMessage,
                        currentLocation: session.currentLocation,
                        destination: session.destination,
                      ),
                      const SizedBox(height: 26),
                      Center(
                        child: Column(
                          children: [
                            AssistantMicrophoneButton(
                              state: session.assistantState,
                              muted: session.isMuted,
                              onPressed: widget.onMicrophonePressed == null
                                  ? null
                                  : () => widget.onMicrophonePressed!(session),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              session.isMuted
                                  ? 'Microphone muted'
                                  : isListening
                                      ? 'Listening…'
                                      : isSpeaking
                                          ? 'Vision is speaking'
                                          : widget.onMicrophonePressed == null
                                              ? 'Voice assistant not connected yet'
                                              : 'Tap the microphone to speak',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: _navy,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Voice assistant connection will be provided '
                              'by your AI integration.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: _navy.withValues(alpha: 0.65),
                                    height: 1.4,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      OutlinedButton.icon(
                        onPressed: () {
                          final muted = !session.isMuted;
                          session.setMuted(muted);
                          widget.onMuteChanged?.call(muted);
                        },
                        icon: Icon(
                          session.isMuted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                        ),
                        label: Text(session.isMuted ? 'Unmute' : 'Mute'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _navy,
                          minimumSize: const Size.fromHeight(54),
                          side: BorderSide(
                            color: _navy.withValues(alpha: 0.22),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.privacy_tip_outlined,
                            size: 17,
                            color: _navy.withValues(alpha: 0.62),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'Your assistant is ready when you are',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: _navy.withValues(alpha: 0.68),
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 50),
                        decoration: BoxDecoration(
                          color: _yellow,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isListening
                            ? 'Listening for your request'
                            : isSpeaking
                                ? 'Assistant response'
                                : 'Navigation starts when your route is ready',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: _blue),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VisionMark extends StatelessWidget {
  const _VisionMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Icon(
        Icons.assistant_navigation,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}

class _AssistantMessageCard extends StatelessWidget {
  const _AssistantMessageCard({
    required this.message,
    required this.currentLocation,
    required this.destination,
  });

  final String message;
  final String? currentLocation;
  final String? destination;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF12366B);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2EAF5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1012366B),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF1769D2),
              ),
              const SizedBox(width: 9),
              Text(
                'VISION ASSISTANT',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: navy,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: navy,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
          ),
          if (currentLocation != null || destination != null) ...[
            const SizedBox(height: 14),
            _LocationRow(
              label: 'Starting point',
              value: currentLocation ?? 'Not provided yet',
            ),
            const SizedBox(height: 7),
            _LocationRow(
              label: 'Destination',
              value: destination ?? 'Not provided yet',
            ),
          ],
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            color: Color(0xFF12366B),
            fontWeight: FontWeight.w700,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Color(0xFF12366B)),
          ),
        ),
      ],
    );
  }
}

PageRoute<T> _fadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(
          opacity: animation,
          child: child,
        ),
    transitionDuration: const Duration(milliseconds: 420),
  );
}
