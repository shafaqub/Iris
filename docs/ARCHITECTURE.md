# System Architecture — Iris

## Code Flow
```text
Node.js BLE simulator (Wokwi)
   | HTTP POST: beacon ID + RSSI
   v
Node.js / Express backend <----> beacons.json
   |                              six reference coordinates
   | position / route APIs
   v
Flutter Iris application
   |-- Floor-map UI and navigation state
   |-- PositionService (HTTP)
   |-- IrisVoiceService (microphone + WebSocket)
   |
   +---- HTTPS token request ----> Backend AI route
                                      |
                                      v
                                 xAI Realtime API
                                 grok-voice-latest
```

## Flutter Client
- `lib/main.dart` initializes the app, theme, navigation session and Iris voice service.
- `lib/screens/floor_map_screen.dart` handles map position polling, destination synchronization, route updates and manual movement controls.
- `lib/widgets/floor_map_painter.dart` draws the floor rooms, corridor, doors, route, destination and user marker.
- `lib/services/position_service.dart` calls the backend position/navigation endpoints.
- `lib/services/voice_service.dart` handles microphone capture, xAI Realtime WebSocket events and audio playback.
- `lib/services/ai_service.dart` requests a temporary AI token from the backend.
- `lib/models/navigation_session.dart` stores shared assistant/navigation state.

## Backend
`backend/server.js` starts Express on port 5000, loads `backend/data/beacons.json`, keeps in-memory user positions/destinations/modes, and provides positioning and navigation endpoints. In-memory state is cleared when the backend process restarts.

## Position estimation
The six configured beacon entries have IDs, location labels and normalized x/y coordinates relative to the 1600 × 1000 map. For each detection, the backend:
1. Validates device ID and beacon array.
2. Filters unknown IDs and non-numeric RSSI values.
3. Selects the strongest reading (for example, -45 dBm is stronger than -70 dBm).
4. Converts RSSI to a weight.
5. Calculates a weighted average of beacon coordinates.
6. Applies smoothing when multiple readings and a previous non-keyboard position are available.
7. Adds zone, strongest beacon ID, RSSI, confidence and timestamp metadata.

The simulator sends one beacon per request using fixed sample RSSI values. It demonstrates API data flow, not radio propagation or physical BLE scanning.

## A* route calculation
The backend graph includes main-corridor nodes, eight room-door connections, room-center nodes, and a separate stairs entrance/target connection. The route calculator connects the current position and selected destination to the graph and runs A* search. Returned route points are normalized x/y coordinates for the Flutter map.

The graph and map are prototype geometry. Route distance is calculated in map-coordinate units and is not a surveyed real-world distance.

## Voice flow
1. Flutter requests microphone permission.
2. Flutter calls `POST /api/ai/session`.
3. Backend uses server-side GROK_XAI_API_KEY to request a short-lived xAI client token.
4. Flutter opens a WebSocket to xAI Realtime using the temporary token.
5. The voice service configures the session and starts microphone capture when ready and unmuted.
6. Audio/events flow over the WebSocket; generated audio is played in the app.
7. Map navigation announcements can be sent to Iris as text prompts to speak.

The configured model string is `grok-voice-latest`. The service instructions include “Hey Iris” as the wake phrase. Availability depends on xAI access/quota, network and microphone permission.

## Deployment considerations
Beacon coordinates need surveying and calibration. RSSI fluctuates with walls, bodies, reflections, device orientation and hardware. Backend state is in-memory. Real-world use requires hardware trials, route validation, signal-loss handling, security review and accessibility evaluation.
