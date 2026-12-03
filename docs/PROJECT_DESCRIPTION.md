# Project Description — Iris Indoor Navigation Assistant

## Overview
Iris is a Flutter indoor-navigation prototype backed by a Node.js/Express service. It explores how a mapped floor, BLE-style beacon detections, RSSI-based position estimation, graph-based route calculation and voice interaction can be combined to guide a user toward a selected indoor destination.

## Problem
GPS may be unreliable indoors. A user in a large educational building may need directions to a particular classroom or facility rather than only to the building entrance. This project demonstrates a prototype indoor workflow using configured beacon reference points and a floor map.

## Objectives
- Display a named indoor floor plan and supported destinations.
- Accept beacon identifiers and RSSI readings through a backend API.
- Estimate a position from configured beacon coordinates.
- Calculate a route through a simplified graph of corridors and room entrances.
- Support manual position simulation for development.
- Provide optional voice interaction and spoken navigation announcements.

## Mapped destinations
The current backend and Flutter floor-plan model define nine areas: Computer Lab, LC 304, LC 305, LC 306, LC 307, LC 308, Washroom, Lift and Stairs. These are destination areas, not a count of installed beacons.

## Technical implementation
**Flutter:** The app is branded Iris. Its main entry point initializes the voice service and navigation session, shows a welcome experience and then displays the floor-map screen. The map screen polls the backend for position and navigation information.

**Backend:** The Express server listens on port 5000, loads beacon reference data from `backend/data/beacons.json`, and stores position, destination and mode state in memory.

**Positioning:** Six configured beacon entries each contain a label and normalized x/y coordinate. The BLE detection endpoint validates known IDs and numeric RSSI values, calculates an RSSI-weighted average, and records the strongest beacon and its RSSI.

**Simulation:** `backend/simulators/esp32_simulator.js` sends fixed sample RSSI values to the backend, cycling through six example locations every three seconds. This demonstrates the software data flow; it is not a physical BLE scan.

**Routing:** The backend builds a graph from corridor points, eight room-door connections, room-center nodes and a stairs connection. It uses A* search to calculate a route when the current position and selected destination can be connected to the graph. Distances are in the prototype map coordinate scale, not calibrated metres.

**Voice:** The Flutter service connects to xAI Realtime using `grok-voice-latest`. The backend creates a short-lived client token using `XAI_API_KEY`. Voice requires an xAI key, network access, microphone permission and available service quota.

## Demonstration flow
1. Start the backend.
2. Run the Node.js beacon simulator.
3. Launch the Flutter app.
4. Verify that the backend receives detections and returns a beacon ID, numeric RSSI and estimated coordinates.
5. Set a supported destination and inspect the route/navigation response.
6. If xAI voice is configured, test the “Hey Iris” interaction and spoken navigation updates.

## Scope and limitations
This is a software prototype. It does not establish physical beacon installation, surveyed beacon coordinates, certified positioning accuracy, obstacle avoidance, calibrated metre distances, guaranteed ETA, or accessibility certification. The map painter currently draws the floor, route, destination and user; beacon markers are not currently drawn. The project needs physical hardware trials, calibration, route validation and accessibility testing before real-world deployment.
