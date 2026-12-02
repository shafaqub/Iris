import 'package:flutter/material.dart';

import 'models/navigation_session.dart';
import 'screens/welcome_screen.dart';

void main() {
  runApp(const IndoorNavigationApp());
}

class IndoorNavigationApp extends StatefulWidget {
  const IndoorNavigationApp({
    this.onMicrophonePressed,
    this.onMuteChanged,
    super.key,
  });

  final ValueChanged<NavigationSession>? onMicrophonePressed;
  final ValueChanged<bool>? onMuteChanged;

  @override
  State<IndoorNavigationApp> createState() => _IndoorNavigationAppState();
}

class _IndoorNavigationAppState extends State<IndoorNavigationApp> {
  final NavigationSession _session = NavigationSession();

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Vision',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1769D2),
          primary: const Color(0xFF1769D2),
          secondary: const Color(0xFFFFC928),
        ),
      ),
      home: WelcomeScreen(
        session: _session,
        onMicrophonePressed: widget.onMicrophonePressed,
        onMuteChanged: widget.onMuteChanged,
      ),
      
    );
  }
}
