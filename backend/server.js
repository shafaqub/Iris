import express from "express";
import cors from "cors";
import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";
import "dotenv/config";
import aiRoutes from "./routes/ai.routes.js";

const app = express();
const PORT = 5000;

app.use(cors());
app.use(express.json());

app.use("/api/ai", aiRoutes);

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const beaconsPath = path.join(
  __dirname,
  "data",
  "beacons.json"
);

let beacons = {};

try {
  const fileData = fs.readFileSync(
    beaconsPath,
    "utf8"
  );

  beacons = JSON.parse(fileData);

  console.log(
    `Loaded ${Object.keys(beacons).length} beacons.`
  );
} catch (error) {
  console.error(
    "Could not load beacons.json:",
    error.message
  );
}

const userPositions = new Map();

/*
  EXACT same normalized boundaries
  used by the Flutter floor map.

  x = left -> right
  y = top -> bottom
*/

const MAP_SIZE = {
  width: 1600,
  height: 1000,
};

// All boundaries use normalized coordinates (0 to 1).
// They correspond to the Flutter floor map's 1600 x 1000 layout.

const ROOM_ZONES = {
  LAB: {
    name: "Computer Lab",
    type: "room",
    left: 80 / 1600,
    top: 100 / 1000,
    right: 330 / 1600,
    bottom: 405 / 1000,
  },
  LC304: {
    name: "LC 304",
    type: "classroom",
    left: 380 / 1600,
    top: 100 / 1000,
    right: 585 / 1600,
    bottom: 405 / 1000,
  },
  LC305: {
    name: "LC 305",
    type: "classroom",
    left: 620 / 1600,
    top: 100 / 1000,
    right: 825 / 1600,
    bottom: 405 / 1000,
  },
  LC306: {
    name: "LC 306",
    type: "classroom",
    left: 860 / 1600,
    top: 100 / 1000,
    right: 1065 / 1600,
    bottom: 405 / 1000,
  },
  LC307: {
    name: "LC 307",
    type: "classroom",
    left: 1100 / 1600,
    top: 100 / 1000,
    right: 1305 / 1600,
    bottom: 405 / 1000,
  },
  LC308: {
    name: "LC 308",
    type: "classroom",
    left: 1340 / 1600,
    top: 100 / 1000,
    right: 1545 / 1600,
    bottom: 405 / 1000,
  },
  WASHROOM: {
    name: "Washroom",
    type: "room",
    left: 250 / 1600,
    top: 585 / 1000,
    right: 520 / 1600,
    bottom: 775 / 1000,
  },
  LIFT: {
    name: "Lift",
    type: "facility",
    left: 680 / 1600,
    top: 585 / 1000,
    right: 920 / 1600,
    bottom: 775 / 1000,
  },
  STAIRS: {
    name: "Stairs",
    type: "stairs",
    left: 1120 / 1600,
    top: 585 / 1000,
    right: 1390 / 1600,
    bottom: 775 / 1000,
  },
};



const DOORS = [
  { id: "D01", roomId: "LAB", x: 205, y: 405 },
  { id: "D02", roomId: "LC304", x: 482, y: 405 },
  { id: "D03", roomId: "LC305", x: 722, y: 405 },
  { id: "D04", roomId: "LC306", x: 962, y: 405 },
  { id: "D05", roomId: "LC307", x: 1202, y: 405 },
  { id: "D06", roomId: "LC308", x: 1442, y: 405 },
  { id: "D07", roomId: "WASHROOM", x: 385, y: 585 },
  { id: "D08", roomId: "LIFT", x: 800, y: 585 },
].map((door) => ({
  ...door,
  x: door.x / MAP_SIZE.width,
  y: door.y / MAP_SIZE.height,
}));


// Active navigation destination for each device.
const userDestinations = new Map();
const positionModes = new Map();

// Distance threshold for detecting a door.
// This is approximately 29 map pixels.
const DOOR_THRESHOLD = 0.018;

app.get("/", (req, res) => {
  res.json({
    message: "Indoor Navigation Backend is running",
  });
});

app.post("/api/ble/detection", (req, res) => {
  const {
    device_id,
    beacons: detectedBeacons,
  } = req.body;

  if (
    !device_id ||
    !Array.isArray(detectedBeacons)
  ) {
    return res.status(400).json({
      error:
        "device_id and beacons array are required",
    });
  }

    // Do not let BLE overwrite keyboard-controlled movement.
  if (positionModes.get(device_id) === "keyboard") {
    return res.json({
      success: true,
      ignored: true,
      message: "Keyboard simulation is controlling this position",
    });
  }

  if (detectedBeacons.length === 0) {
    return res.status(400).json({
      error: "No beacons detected",
    });
  }

  const validBeacons =
    detectedBeacons.filter((beacon) => {
      return (
        beacon.id &&
        typeof beacon.rssi === "number" &&
        beacons[beacon.id]
      );
    });

  if (validBeacons.length === 0) {
    return res.status(400).json({
      error: "No known beacons detected",
    });
  }

  /*
    Find strongest beacon.
  */
  let strongestBeacon = validBeacons[0];

  for (const beacon of validBeacons) {
    if (
      beacon.rssi >
      strongestBeacon.rssi
    ) {
      strongestBeacon = beacon;
    }
  }

  /*
    -----------------------------------------
    STEP 1
    RSSI weighted position
    -----------------------------------------
  */

  let totalWeight = 0;
  let weightedX = 0;
  let weightedY = 0;

  for (const beacon of validBeacons) {
    const info = beacons[beacon.id];

    const weight =
      calculateWeight(
        beacon.rssi
      );

    totalWeight += weight;

    weightedX +=
      info.x * weight;

    weightedY +=
      info.y * weight;
  }

  let x =
    weightedX /
    totalWeight;

  let y =
    weightedY /
    totalWeight;

  x = clamp(x, 0.02, 0.98);
  y = clamp(y, 0.02, 0.98);

  const rawX = x;
  const rawY = y;

  /*
    -----------------------------------------
    STEP 2
    Smooth the RSSI estimate
    -----------------------------------------
  */

  const previousPosition =
    userPositions.get(device_id);
    
  if (
    previousPosition &&
    previousPosition.source !== "keyboard"
  ) {
    const smoothing = 0.35;

    x =
      previousPosition.x * (1 - smoothing) +
      x * smoothing;

    y =
      previousPosition.y * (1 - smoothing) +
      y * smoothing;
  }

  x = clamp(x, 0.02, 0.98);
  y = clamp(y, 0.02, 0.98);


  

  /*
    -----------------------------------------
    STEP 7
    Final location name
    -----------------------------------------
  */


const space = getSpaceFromPoint(x, y);

const location = space.name;
const zoneType = space.type;

const mapMatched = false;


  /*
    -----------------------------------------
    STEP 8
    Confidence
    -----------------------------------------
  */

  const confidence = calculateConfidence(
    strongestBeacon.rssi,
    validBeacons.length
  );

  const currentPosition = {
    location,
    zone: zoneType,
    source: "ble",

    x: Number(x.toFixed(4)),
    y: Number(y.toFixed(4)),

    beaconId: strongestBeacon.id,
    rssi: strongestBeacon.rssi,

    confidence,
    mapMatched,

    // Timestamp of the latest valid BLE detection
    lastSeenAt: Date.now(),

    // A valid detection means the signal is currently active
    signalStatus: "active",

    rawPosition: {
      x: Number(rawX.toFixed(4)),
      y: Number(rawY.toFixed(4)),
    },
  };

  const navigation = evaluateNavigation(
    device_id,
    currentPosition
  );

  Object.assign(currentPosition, navigation);

  userPositions.set(
    device_id,
    currentPosition
  );

  console.log(
    `\nPosition for ${device_id}:`
  );

  console.log(
    "Detected beacons:"
  );

  for (
    const beacon of validBeacons
  ) {
    console.log(
      `  ${beacon.id} -> ${beacon.rssi} dBm`
    );
  }

  console.log(
    "Strongest beacon:",
    strongestBeacon.id
  );

  console.log(
    "Raw position:",
    {
      x: rawX,
      y: rawY,
    }
  );

  console.log(
    "Final map position:",
    currentPosition
  );

  res.json({
    success: true,
    device_id,
    position: currentPosition,
  });
});

app.get(
  "/api/position/:deviceId",
  (req, res) => {
    const deviceId = req.params.deviceId;

    const position = userPositions.get(deviceId);

    // No position has ever been received
    if (!position) {
      return res.json({
        success: true,
        device_id: deviceId,
        position: {
          location: "Unknown",
          zone: "unknown",
          x: 0.15,
          y: 0.82,
          beaconId: null,
          rssi: null,
          confidence: 0,
          mapMatched: false,
          signalStatus: "lost",
          lastSeenAt: null,
          signalAgeMs: null,
          rawPosition: {
            x: 0.15,
            y: 0.82,
          },
        },
      });
    }

    // Calculate how long ago the last valid signal arrived
    const signalAgeMs = Date.now() - position.lastSeenAt;

    const signalStatus =
      signalAgeMs <= 10000 ? "active" : "lost";

    res.json({
      success: true,
      device_id: deviceId,
      position: {
        ...position,
        signalStatus,
        signalAgeMs,
      },
    });
  }
);

function calculateWeight(rssi) {
  const minimumRssi = -95;

  const adjustedRssi =
    Math.max(
      rssi,
      minimumRssi
    );

  return Math.pow(
    10,
    (adjustedRssi + 95) /
      20
  );
}




function calculateConfidence(
  strongestRssi,
  beaconCount
) {
  let signalConfidence = 0.4;

  if (strongestRssi >= -45) {
    signalConfidence = 1.0;
  } else if (strongestRssi >= -55) {
    signalConfidence = 0.9;
  } else if (strongestRssi >= -65) {
    signalConfidence = 0.75;
  } else if (strongestRssi >= -75) {
    signalConfidence = 0.6;
  }

  const beaconConfidence = Math.min(
    beaconCount / 4,
    1
  );

  const finalConfidence =
    signalConfidence * 0.7 +
    beaconConfidence * 0.3;

  return Number(finalConfidence.toFixed(2));
}

function clamp(
  value,
  min,
  max
) {
  return Math.min(
    Math.max(
      value,
      min
    ),
    max
  );
}


function getSpaceFromPoint(x, y) {
  for (const [id, zone] of Object.entries(ROOM_ZONES)) {
    if (
      x >= zone.left &&
      x <= zone.right &&
      y >= zone.top &&
      y <= zone.bottom
    ) {
      return {
        id,
        name: zone.name,
        type: zone.type,
      };
    }
  }

  // Main corridor.
  if (
    x >= 65 / 1600 &&
    x <= 1535 / 1600 &&
    y >= 405 / 1000 &&
    y <= 585 / 1000
  ) {
    return {
      id: "MAIN_CORRIDOR",
      name: "Main Corridor",
      type: "corridor",
    };
  }

  if (y > 905 / 1000) {
    return {
      id: "OUTSIDE",
      name: "Outside",
      type: "outside",
    };
  }

  return {
    id: "OPEN_FLOOR",
    name: "Open Floor",
    type: "open_floor",
  };
}

function getNearestDoor(x, y) {
  let nearest = null;
  let minimumDistance = Infinity;

  for (const door of DOORS) {
    const distance = Math.hypot(
      x - door.x,
      y - door.y
    );

    if (distance < minimumDistance) {
      minimumDistance = distance;
      nearest = door;
    }
  }

  if (minimumDistance > DOOR_THRESHOLD) {
    return null;
  }

  return {
    ...nearest,
    distance: Number(minimumDistance.toFixed(4)),
  };
}



function evaluateNavigation(deviceId, position) {
  const space = getSpaceFromPoint(position.x, position.y);
  const door = getNearestDoor(position.x, position.y);
  const destination = userDestinations.get(deviceId);

  let destinationReached = false;
  let navigationMessage = "Navigation in progress";

  if (door) {
    destinationReached =
      destination?.doorId === door.id;

    navigationMessage = destinationReached
      ? `Destination reached: ${destination.name}`
      : `Door detected: ${door.id}. Destination not reached`;
  } else if (
    destination?.spaceId === "STAIRS" &&
    space.id === "STAIRS"
  ) {
    destinationReached = true;
    navigationMessage = "Destination reached: Stairs";
  } else if (
    destination &&
    !destination.doorId &&
    destination.spaceId === space.id
  ) {
    destinationReached = true;
    navigationMessage = `Destination reached: ${destination.name}`;
  } else if (space.id === "STAIRS") {
    navigationMessage = "Stairs area detected";
  } else if (space.id !== "OPEN_FLOOR") {
    navigationMessage = `${space.name} detected`;
  }

  return {
    space,
    detectedDoor: door
      ? {
          id: door.id,
          roomId: door.roomId,
          distance: door.distance,
        }
      : null,
    destination: destination || null,
    destinationReached,
    navigationMessage,
  };
}


// Get all map geometry and door coordinates.
app.get("/api/map", (req, res) => {
  res.json({
    success: true,
    mapSize: MAP_SIZE,
    rooms: ROOM_ZONES,
    doors: DOORS,
    corridor: {
      id: "MAIN_CORRIDOR",
      left: 65 / 1600,
      top: 405 / 1000,
      right: 1535 / 1600,
      bottom: 585 / 1000,
    },
  });
});

// Select a destination by room ID.
// Example: { "destinationId": "LC304" }
app.post("/api/navigation/:deviceId/destination", (req, res) => {
  const { deviceId } = req.params;
  
  const { destinationId } = req.body;

  const destination = ROOM_ZONES[destinationId];

  if (!destination) {
    return res.status(400).json({
      success: false,
      error: "Unknown destination",
    });
  }

  const destinationDoor = DOORS.find(
    (door) => door.roomId === destinationId
  );

  const target = {
    spaceId: destinationId,
    name: destination.name,
    doorId: destinationDoor?.id || null,
  };

  userDestinations.set(deviceId, target);

  res.json({
    success: true,
    message: `Navigation started to ${destination.name}`,
    destination: target,
  });
});

// Cancel navigation.
app.delete("/api/navigation/:deviceId/destination", (req, res) => {
  userDestinations.delete(req.params.deviceId);

  res.json({
    success: true,
    message: "Navigation cancelled",
  });
});

// Keyboard/manual position update.
// Coordinates must be normalized between 0 and 1.
app.post("/api/position/:deviceId/manual", (req, res) => {
  const { deviceId } = req.params;
  const { x, y } = req.body;

  if (
    typeof x !== "number" ||
    typeof y !== "number" ||
    x < 0 || x > 1 ||
    y < 0 || y > 1
  ) {
    return res.status(400).json({
      success: false,
      error: "Valid normalized x and y coordinates are required",
    });
  }

  positionModes.set(deviceId, "keyboard");

  const previous = userPositions.get(deviceId);

  const position = {
    ...(previous || {}),
    x: Number(x.toFixed(4)),
    y: Number(y.toFixed(4)),
    location: getSpaceFromPoint(x, y).name,
    zone: getSpaceFromPoint(x, y).type,
    beaconId: "KEYBOARD_SIMULATION",
    confidence: 1,
    mapMatched: false,
    lastSeenAt: Date.now(),
    signalStatus: "active",
    signalAgeMs: 0,
    source: "keyboard",
  };

  const navigation = evaluateNavigation(deviceId, position);

  Object.assign(position, navigation);

  userPositions.set(deviceId, position);

  res.json({
    success: true,
    device_id: deviceId,
    position,
  });
});

// Current navigation and door status.
app.get("/api/navigation/:deviceId", (req, res) => {
  const position = userPositions.get(req.params.deviceId);

  if (!position) {
    return res.json({
      success: true,
      position: null,
      message: "No position available",
    });
  }

  res.json({
    success: true,
    position,
    navigation: {
      destination: position.destination || null,
      detectedDoor: position.detectedDoor || null,
      destinationReached: position.destinationReached || false,
      message: position.navigationMessage || "Waiting for position",
      space: position.space || null,
    },
  });
});

// Switch between keyboard simulation and BLE tracking.
app.post("/api/position/:deviceId/mode", (req, res) => {
  const { deviceId } = req.params;
  const { mode } = req.body;

  if (!["keyboard", "ble"].includes(mode)) {
    return res.status(400).json({
      success: false,
      error: "Mode must be keyboard or ble",
    });
  }

  positionModes.set(deviceId, mode);

  res.json({
    success: true,
    deviceId,
    mode,
  });
});

app.listen(
  PORT,
  "0.0.0.0",
  () => {
    console.log(
      `Backend running on http://localhost:${PORT}`
    );
  }
);