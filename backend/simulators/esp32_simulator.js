
const API_URL = "http://localhost:5000/api/ble/detection";
const DEVICE_ID = "user_001";

// Simulated movement through the building.
// Each location represents the strongest detected beacon.
const movementPath = [
  {
    location: "Outside",
    beacons: [{ id: "BEACON_OUTSIDE", rssi: -45 }],
  },
  {
    location: "Open Floor Left",
    beacons: [{ id: "BEACON_CENTER_LEFT", rssi: -48 }],
  },
  {
    location: "Computer Lab 01",
    beacons: [{ id: "BEACON_LAB", rssi: -45 }],
  },
  {
    location: "Open Floor Right",
    beacons: [{ id: "BEACON_CENTER_RIGHT", rssi: -47 }],
  },
  {
    location: "Stairs",
    beacons: [{ id: "BEACON_STAIRS", rssi: -45 }],
  },
  {
    location: "Washroom",
    beacons: [{ id: "BEACON_WASHROOM", rssi: -46 }],
  },
];

const delay = (ms) =>
  new Promise((resolve) => setTimeout(resolve, ms));

async function sendDetection(step) {
  const response = await fetch(API_URL, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      device_id: DEVICE_ID,
      beacons: step.beacons,
    }),
  });

  const result = await response.json();

  if (!response.ok) {
    throw new Error(JSON.stringify(result));
  }

  console.log("--------------------------------");
  console.log("Simulated location:", step.location);
  console.log("Backend location:", result.position.location);
  console.log("Beacon:", result.position.beaconId);
  console.log("RSSI:", result.position.rssi, "dBm");
  console.log(
    "Coordinates:",
    result.position.x,
    result.position.y
  );
}

async function startSimulation() {
  console.log("SMART-I ESP32 Beacon Simulator");
  console.log("Device:", DEVICE_ID);
  console.log("Press Ctrl+C to stop.");

  let index = 0;

  while (true) {
    const step = movementPath[index];

    try {
      await sendDetection(step);
    } catch (error) {
      console.error("Simulation error:", error.message);
    }

    index = (index + 1) % movementPath.length;

    await delay(3000);
  }
}

startSimulation();
