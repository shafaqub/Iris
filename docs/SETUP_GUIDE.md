# Setup Guide — Iris (Windows PowerShell)

## Prerequisites
- Git
- Flutter SDK and the Dart SDK version required by the root `pubspec.yaml`
- Android Studio/Android SDK and an emulator, or another supported Flutter device
- Node.js 18+ (Node.js 20 LTS or newer recommended) and npm
- An xAI API key if testing the voice assistant

Check installations:
```powershell
git --version
flutter --version
dart --version
node --version
npm --version
```

## 1. Clone or open the repository
```powershell
git clone https://github.com/shafaqub/vision_app_AI.git
cd vision_app_AI
```
If the source is already on your computer, open PowerShell in that project folder.

## 2. Install and start the backend
```powershell
cd .\backend
npm install
Copy-Item .env.example .env
notepad .env
```

Add your own key if voice is required:
```dotenv
XAI_API_KEY=your_xai_api_key_here
```

Save, then start the backend:
```powershell
npm.cmd start
```
Keep this terminal open. The backend listens on port 5000. Positioning and routing can be tested without an xAI key; the AI session endpoint cannot.

## 3. Test backend health
```powershell
Invoke-RestMethod http://localhost:5000/
```

## 4. Run the beacon simulator
From the repository root:
```powershell
node .\backend\simulators\esp32_simulator.js
```
It sends a sample JSON detection to the backend every three seconds and cycles through six configured reference points. This is a software simulation, not a real Bluetooth scan.

Check the latest position:
```powershell
Invoke-RestMethod http://localhost:5000/api/position/user_001 |
  ConvertTo-Json -Depth 10
```
After a valid BLE detection, the position should contain a beacon ID and numeric RSSI. Before the first detection, the fallback position has null RSSI and beacon ID.

## 5. Run Flutter
Open a third terminal at the repository root:
```powershell
flutter pub get
flutter devices
flutter run
```
For Chrome, if supported:
```powershell
flutter run -d chrome
```

## 6. Configure the backend address for your device
The current Flutter service selects:
- Web: `http://localhost:5000`
- Android emulator: `http://10.0.2.2:5000`
- Other native targets: a LAN IP configured in `lib/services/position_service.dart`

For a physical Android phone, replace that LAN IP with the development PC's current private IPv4 address. The phone and PC must be on the same reachable network, and the firewall must allow port 5000. Do not use phone-localhost to reach the PC.

## 7. Manual positioning and RSSI
Manual-position requests set the source to `keyboard` and RSSI to null because they use supplied x/y coordinates, not BLE readings. In keyboard mode, incoming BLE detections are ignored. Use the app's “Return to BLE” control or run:
```powershell
Invoke-RestMethod -Method Post `
  -Uri http://localhost:5000/api/position/user_001/mode `
  -ContentType "application/json" `
  -Body '{"mode":"ble"}'
```

## 8. Voice troubleshooting
Voice requires a valid key in `backend/.env`, internet, microphone permission and available xAI quota. If startup fails, inspect backend logs for token errors and verify key/account permissions. Never put the permanent API key in Flutter code or commit it.


