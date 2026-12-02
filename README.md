# Vision

Vision is an indoor-navigation Flutter app. The current frontend flow is:

1. `WelcomeScreen` shows for about 5.5 seconds, then transitions to the
   voice-assistant UI.
2. `VoiceAssistantScreen` waits for the integration layer to confirm that the
   start and destination are known and the route is ready.
3. `FloorMapScreen` displays the existing indoor floor plan, live user position,
   optional route/destination overlays, and navigation controls.

## Frontend files

- `lib/main.dart` — app theme and initial screen.
- `lib/screens/welcome_screen.dart` — timed welcome screen and transition.
- `lib/screens/voice_assistant_screen.dart` — assistant UI and route-ready
  navigation.
- `lib/screens/floor_map_screen.dart` — navigation instruction, existing map,
  position updates, and microphone controls.
- `lib/models/navigation_session.dart` — integration-facing assistant and
  navigation state.
- `lib/widgets/assistant_microphone_button.dart` — reusable microphone control.
- `lib/widgets/floor_map_painter.dart` — existing floor layout and beacon
  drawing, with optional route and destination overlays.

## AI/navigation integration

Pass `onMicrophonePressed` and `onMuteChanged` to `IndoorNavigationApp` to
connect the team's assistant implementation. The microphone callback receives
the app's shared `NavigationSession`, which the integration can update to render
its state:

- `setAssistantState(AssistantVisualState.listening)` /
  `setAssistantState(AssistantVisualState.speaking)` for the visual status.
- `showAssistantResponse(...)` to display an assistant message.
- `updateRecognizedLocations(...)` to show recognized locations.
- `setMuted(...)` to reflect the integration's mute state.

Only call `markRouteReady(...)` after both locations have been collected and
navigation is ready. This is the event that advances the UI to the map; pressing
the microphone alone does not navigate. The method requires both locations.

Before or after route readiness, the navigation layer can call
`updateInstruction(NavigationInstruction(...))` and `updateRoute(points: [...],
destinationPosition: ...)`. Route coordinates are normalized offsets in the
existing map painter's coordinate space. BLE positioning, the floor layout, and
route calculation remain outside this UI integration.
