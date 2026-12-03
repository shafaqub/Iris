# Iris — Indoor Navigation Assistant

Iris is a Flutter indoor-navigation prototype with a Node.js/Express backend. It demonstrates an indoor floor map, BLE-style position updates using RSSI, route calculation, manual position simulation, and an optional xAI Realtime voice assistant.

> **Prototype status:** The included BLE simulator sends sample JSON detections; it does not scan physical Bluetooth hardware. Beacon coordinates and floor geometry are prototype configuration, not a surveyed installation. This is not a certified or safety-critical navigation system.

## Features in the source
- Flutter app branded Iris with a welcome experience and floor-map/navigation screen.
- Nine mapped destination areas: Computer Lab, LC 304–LC 308, Washroom, Lift and Stairs.
- Six configured beacon reference points in `backend/data/beacons.json`.
- Express endpoint validating beacon IDs/RSSI and calculating an RSSI-weighted position estimate.
- Node.js simulator cycling through six example detections every three seconds.
- A* route search over a simplified graph of corridor points, room entrances and a stairs connection.
- Manual/keyboard position simulation.
- Optional xAI Realtime voice integration using `grok-voice-latest`; requires an xAI key, internet and microphone permission.

## Repository structure
```text
vision_app_AI/
├── lib/                         # Flutter source
│   ├── main.dart
│   ├── screens/
│   ├── services/
│   ├── models/
│   └── widgets/
├── backend/
│   ├── data/beacons.json        # Six reference points
│   ├── routes/ai.routes.js
│   ├── simulators/
│   ├── server.js
│   └── package.json
├── android/
├── pubspec.yaml
└── README.md
```

## Technology
| Layer | Technology |
|---|---|
| Mobile | Flutter / Dart |
| Backend | Node.js / Express |
| Positioning input | Beacon ID + RSSI payload |
| Position estimate | RSSI-weighted configured coordinates |
| Routing | A* over a simplified floor graph |
| Voice | xAI Realtime API over WebSocket |

## Requirements
- Flutter SDK and Dart version required by `pubspec.yaml`.
- Node.js 18+ (Node.js 20 LTS recommended) and npm.
- Android Studio/emulator or another supported Flutter target.
- xAI API key only if testing voice.

## Quick start — Windows PowerShell
Use separate terminals for backend, simulator and Flutter.

### 1. Backend
From the repository root:
```powershell
cd .\backend
npm install
Copy-Item .env.example .env
notepad .env
```

If using voice, add your key to the local `backend/.env`:
```dotenv
XAI_API_KEY=your_xai_api_key_here
```

Then start the backend:
```powershell
npm.cmd start
```
Keep this terminal running. Positioning and routing can be tested without an xAI key; the AI session endpoint requires it.

### 2. BLE detection simulator
In another terminal, from the repository root:
```powershell
node .\backend\simulators\esp32_simulator.js
```
The simulator posts sample detections to `http://localhost:5000/api/ble/detection` every three seconds. It is software simulation, not a real BLE scan.

### 3. Flutter app
In a third terminal, from the repository root:
```powershell
flutter pub get
flutter run
```

For Chrome, if supported:
```powershell
flutter run -d chrome
```

The Flutter position service uses `localhost:5000` for web and `10.0.2.2:5000` for an Android emulator. For a physical phone, change the configured LAN IP in `lib/services/position_service.dart` to the computer's reachable private IP. Both devices must be on the same network.

## Configured beacon reference points
| Beacon ID | Label | Normalized map coordinate (x, y) |
|---|---|---|
| `BEACON_OUTSIDE` | Outside | (0.05, 0.95) |
| `BEACON_LAB` | Computer Lab | (0.128, 0.22) |
| `BEACON_STAIRS` | Stairs | (0.784, 0.74) |
| `BEACON_WASHROOM` | Washroom | (0.241, 0.74) |
| `BEACON_CENTER_LEFT` | Main Corridor Left | (0.25, 0.495) |
| `BEACON_CENTER_RIGHT` | Main Corridor Right | (0.75, 0.495) |

Nine destination areas do not require nine beacons. These six entries are reference points. The current map painter draws the floor, route, destination and user marker; it does not draw beacon markers.

## API overview
| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/` | Health/message |
| GET | `/api/map` | Map dimensions, rooms, doors, corridor |
| POST | `/api/ble/detection` | Submit beacon IDs and RSSI |
| GET | `/api/position/:deviceId` | Read position and signal age |
| POST | `/api/position/:deviceId/manual` | Set manual x/y position |
| POST | `/api/position/:deviceId/mode` | Select `ble` or `keyboard` |
| POST | `/api/navigation/:deviceId/destination` | Set destination and calculate route |
| GET | `/api/navigation/:deviceId` | Read navigation status |
| DELETE | `/api/navigation/:deviceId/destination` | Cancel destination |
| POST | `/api/ai/session` | Request temporary xAI client token |

See [API Reference](docs/API_REFERENCE.md) for examples.

## Documentation
- [Project description](docs/PROJECT_DESCRIPTION.md)
- [Setup guide](docs/SETUP_GUIDE.md)
- [Architecture](docs/ARCHITECTURE.md)
- [API reference](docs/API_REFERENCE.md)
- [Testing, status and limitations](docs/TESTING_AND_LIMITATIONS.md)

## Security and safety
Keep the permanent API key in the ignored local `.env` file. Never commit secrets or put the permanent xAI key in Flutter source. Microphone use should be explained to testers and require consent. This prototype is not certified for life-safety navigation.

## Limitations and future work
Physical BLE trials, beacon surveying/calibration, beacon-marker visualization, measured route distances, signal-loss validation and accessibility testing with blind and low-vision users remain important next steps. See [Testing and limitations](docs/TESTING_AND_LIMITATIONS.md).

## License
No license is declared in this repository. Do not assume unrestricted reuse rights unless a license is added.
