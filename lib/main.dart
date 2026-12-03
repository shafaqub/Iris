
import 'dart:async';

import 'package:flutter/material.dart';

import 'models/navigation_session.dart';
import 'screens/floor_map_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/voice_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const IndoorNavigationApp());
}

class IndoorNavigationApp extends StatelessWidget {
  const IndoorNavigationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Iris',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2378DF),
          primary: const Color(0xFF2378DF),
          secondary: const Color(0xFFFFD34D),
          surface: const Color(0xFFF7FAFF),
        ),
      ),
      home: const IrisMapHost(),
    );
  }
}

class IrisMapHost extends StatefulWidget {
  const IrisMapHost({super.key});

  @override
  State<IrisMapHost> createState() => _IrisMapHostState();
}

class _IrisMapHostState extends State<IrisMapHost> {
  late final IrisVoiceService _iris;

  final NavigationSession _session = NavigationSession();

  bool _showSplash = true;
  bool _starting = false;
  bool _started = false;
  bool _muted = false;
  bool _disposed = false;

  String? _pendingNavigationAnnouncement;

  String _status = 'Starting Iris...';

  @override
  void initState() {
    super.initState();

    _iris = IrisVoiceService(
      onDestinationSet: _onDestinationSet,
    );
  }

  // Called when the splash screen finishes.
  void _onSplashCompleted() {
    if (!mounted || _disposed || !_showSplash) return;

    setState(() {
      _showSplash = false;
    });

    // Start Iris after the navigation screen is displayed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_disposed) {
        unawaited(_startIris());
      }
    });
  }

  Future<void> _startIris() async {
    if (_starting || _started || !mounted || _disposed) return;

    setState(() {
      _starting = true;
      _status = 'Connecting to Iris...';
    });

    try {
      await _iris.start();

      if (!mounted || _disposed) return;

      setState(() {
        _started = true;
        _status = 'Iris is listening for Hey Iris';
      });

      debugPrint('IRIS: automatic startup successful');

      // Deliver the latest announcement received while connecting.
      final pending = _pendingNavigationAnnouncement;
      _pendingNavigationAnnouncement = null;

      if (pending != null && pending.trim().isNotEmpty) {
        await _iris.speakNavigationUpdate(pending);
      }
    } catch (error) {
      if (!mounted || _disposed) return;

      setState(() {
        _status = 'Iris could not start. Check microphone permission.';
      });

      debugPrint('IRIS STARTUP ERROR: $error');
    } finally {
      if (mounted && !_disposed) {
        setState(() {
          _starting = false;
        });
      }
    }
  }

  void _onDestinationSet(String destinationId) {
    if (!mounted || _disposed) return;

    const destinationNames = {
      'LAB': 'Computer Lab',
      'LC304': 'LC304',
      'LC305': 'LC305',
      'LC306': 'LC306',
      'LC307': 'LC307',
      'LC308': 'LC308',
      'WASHROOM': 'Washroom',
      'LIFT': 'Lift',
      'STAIRS': 'Stairs',
    };

    final destination =
        destinationNames[destinationId] ?? destinationId;

    _session.updateRecognizedLocations(
      destination: destination,
    );

    _session.showAssistantResponse(
      'Taking you to $destination.',
    );

    setState(() {
      _status = 'Navigating to $destination';
    });
  }

  // Receives location and route announcements from FloorMapScreen.
  Future<void> _announceNavigation(String message) async {
    if (!mounted || _disposed || message.trim().isEmpty) return;

    if (!_started) {
      _pendingNavigationAnnouncement = message;
      debugPrint('IRIS: navigation announcement queued');
      return;
    }

    try {
      await _iris.speakNavigationUpdate(message);
    } catch (error) {
      debugPrint('IRIS NAVIGATION SPEECH ERROR: $error');
    }
  }

  Future<void> _onMuteChanged(bool muted) async {
    if (_disposed) return;

    _muted = muted;

    try {
      await _iris.setMuted(muted);

      if (!mounted || _disposed) return;

      setState(() {
        _status = muted
            ? 'Iris microphone muted'
            : 'Iris is listening for Hey Iris';
      });
    } catch (error) {
      debugPrint('IRIS MUTE ERROR: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;

    unawaited(_iris.dispose());
    _session.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // First show the branded splash screen.
    if (_showSplash) {
      return WelcomeScreen(
        onCompleted: _onSplashCompleted,
      );
    }

    // After splash, show the actual indoor navigation interface.
    return Stack(
      children: [
        FloorMapScreen(
          session: _session,
          onMuteChanged: _onMuteChanged,
          onNavigationAnnouncement: _announceNavigation,
        ),

        Positioned(
          top: 12,
          right: 12,
          child: SafeArea(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 260),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: _muted
                    ? const Color(0xFF555555)
                    : _started
                        ? const Color(0xFF176B35)
                        : const Color(0xFF12366B),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _muted
                        ? Icons.mic_off
                        : _started
                            ? Icons.mic
                            : Icons.mic_none,
                    size: 17,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      _starting
                          ? 'Connecting Iris...'
                          : _status,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
