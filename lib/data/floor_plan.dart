
class BeaconLocation {
  final String id;
  final String name;
  final double x;
  final double y;

  const BeaconLocation({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
  });
}

// Coordinates are normalized (0.0–1.0).
// They match backend/data/beacons.json.
const beaconLocations = [
  BeaconLocation(
    id: 'BEACON_OUTSIDE',
    name: 'OUTSIDE',
    x: 0.05,
    y: 0.95,
  ),
  BeaconLocation(
    id: 'BEACON_LAB',
    name: 'LAB',
    x: 0.128,
    y: 0.22,
  ),
  BeaconLocation(
    id: 'BEACON_STAIRS',
    name: 'STAIRS',
    x: 0.784,
    y: 0.775,
  ),
  BeaconLocation(
    id: 'BEACON_WASHROOM',
    name: 'WASHROOM',
    x: 0.241,
    y: 0.775,
  ),
  BeaconLocation(
    id: 'BEACON_CENTER_LEFT',
    name: 'CENTER L',
    x: 0.25,
    y: 0.495,
  ),
  BeaconLocation(
    id: 'BEACON_CENTER_RIGHT',
    name: 'CENTER R',
    x: 0.75,
    y: 0.495,
  ),
];
