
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

const beaconsPath = path.join(__dirname, "data", "beacons.json");

let beacons = {};

try {
  const fileData = fs.readFileSync(beaconsPath, "utf8");
  beacons = JSON.parse(fileData);
  console.log(`Loaded ${Object.keys(beacons).length} beacons.`);
} catch (error) {
  console.error("Could not load beacons.json:", error.message);
}

const userPositions = new Map();
const userDestinations = new Map();
const positionModes = new Map();

const MAP_SIZE = {
  width: 1600,
  height: 1000,
};

const DOOR_THRESHOLD = 0.018;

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

// ---------------------------------------------------------
// BASIC HELPERS
// ---------------------------------------------------------

function clamp(value, min, max) {
  return Math.min(Math.max(value, min), max);
}

function calculateWeight(rssi) {
  const minimumRssi = -95;
  const adjustedRssi = Math.max(rssi, minimumRssi);

  return Math.pow(10, (adjustedRssi + 95) / 20);
}

function calculateConfidence(strongestRssi, beaconCount) {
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

  const beaconConfidence = Math.min(beaconCount / 4, 1);

  return Number(
    (signalConfidence * 0.7 + beaconConfidence * 0.3).toFixed(2)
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
    const distance = Math.hypot(x - door.x, y - door.y);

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

// ---------------------------------------------------------
// A* ROUTING GRAPH
// ---------------------------------------------------------

function distanceBetween(a, b) {
  return Math.hypot(
    (a.x - b.x) * MAP_SIZE.width,
    (a.y - b.y) * MAP_SIZE.height
  );
}

function addGraphNode(nodes, edges, id, x, y) {
  nodes.set(id, { id, x, y });

  if (!edges.has(id)) {
    edges.set(id, []);
  }
}

function connectGraphNodes(nodes, edges, firstId, secondId) {
  const first = nodes.get(firstId);
  const second = nodes.get(secondId);

  if (!first || !second) return;

  const cost = distanceBetween(first, second);

  edges.get(firstId).push({
    id: secondId,
    cost,
  });

  edges.get(secondId).push({
    id: firstId,
    cost,
  });
}

function buildRoutingGraph() {
  const nodes = new Map();
  const edges = new Map();

  // Main corridor centerline.
  const corridorY = 495 / 1000;

  const corridorXs = [
    65,
    ...DOORS.map((door) => door.x * MAP_SIZE.width),
    1255,
    1535,
  ];

  const uniqueXs = [...new Set(corridorXs)].sort((a, b) => a - b);

  for (const x of uniqueXs) {
    const id = `CORRIDOR_${Math.round(x)}`;

    addGraphNode(
      nodes,
      edges,
      id,
      x / MAP_SIZE.width,
      corridorY
    );
  }

  // Connect corridor nodes in order.
  for (let i = 0; i < uniqueXs.length - 1; i++) {
    const firstId = `CORRIDOR_${Math.round(uniqueXs[i])}`;
    const secondId = `CORRIDOR_${Math.round(uniqueXs[i + 1])}`;

    connectGraphNodes(nodes, edges, firstId, secondId);
  }

  // Connect every room entrance to the corridor.
  for (const door of DOORS) {
    const doorNodeId = `DOOR_${door.id}`;
    const corridorNodeId = `CORRIDOR_${Math.round(
      door.x * MAP_SIZE.width
    )}`;

    addGraphNode(
      nodes,
      edges,
      doorNodeId,
      door.x,
      door.y
    );

    connectGraphNodes(
      nodes,
      edges,
      corridorNodeId,
      doorNodeId
    );

    const room = ROOM_ZONES[door.roomId];

    const roomCenterX = (room.left + room.right) / 2;
    const roomCenterY = (room.top + room.bottom) / 2;

    const roomNodeId = `ROOM_${door.roomId}`;

    addGraphNode(
      nodes,
      edges,
      roomNodeId,
      roomCenterX,
      roomCenterY
    );

    connectGraphNodes(
      nodes,
      edges,
      doorNodeId,
      roomNodeId
    );
  }

  // Stairs have no modeled door, so add a corridor entrance.
  const stairsEntryId = "STAIRS_ENTRY";
  const stairsTargetId = "STAIRS_TARGET";
  const stairsCorridorId = "CORRIDOR_1255";

  addGraphNode(
    nodes,
    edges,
    stairsEntryId,
    1255 / 1600,
    585 / 1000
  );

  addGraphNode(
    nodes,
    edges,
    stairsTargetId,
    1255 / 1600,
    680 / 1000
  );

  connectGraphNodes(
    nodes,
    edges,
    stairsCorridorId,
    stairsEntryId
  );

  connectGraphNodes(
    nodes,
    edges,
    stairsEntryId,
    stairsTargetId
  );

  return { nodes, edges, uniqueXs };
}

// A* shortest path search.
function findAStarPath(nodes, edges, startId, goalId) {
  const openSet = new Set([startId]);
  const cameFrom = new Map();

  const gScore = new Map();
  const fScore = new Map();

  for (const id of nodes.keys()) {
    gScore.set(id, Infinity);
    fScore.set(id, Infinity);
  }

  gScore.set(startId, 0);
  fScore.set(
    startId,
    distanceBetween(nodes.get(startId), nodes.get(goalId))
  );

  while (openSet.size > 0) {
    let currentId = null;
    let lowestScore = Infinity;

    for (const id of openSet) {
      const score = fScore.get(id) ?? Infinity;

      if (score < lowestScore) {
        lowestScore = score;
        currentId = id;
      }
    }

    if (currentId === goalId) {
      const path = [];
      let current = goalId;

      while (current) {
        path.unshift(nodes.get(current));
        current = cameFrom.get(current);
      }

      return path;
    }

    openSet.delete(currentId);

    for (const neighbor of edges.get(currentId) || []) {
      const tentativeScore =
        (gScore.get(currentId) ?? Infinity) + neighbor.cost;

      if (tentativeScore < (gScore.get(neighbor.id) ?? Infinity)) {
        cameFrom.set(neighbor.id, currentId);
        gScore.set(neighbor.id, tentativeScore);

        const heuristic = distanceBetween(
          nodes.get(neighbor.id),
          nodes.get(goalId)
        );

        fScore.set(neighbor.id, tentativeScore + heuristic);
        openSet.add(neighbor.id);
      }
    }
  }

  return null;
}

function getRouteInstruction(route, destinationName) {
  if (!route || route.length < 2) {
    return `Continue to ${destinationName}.`;
  }

  const first = route[0];
  const next = route[1];

  const dx = (next.x - first.x) * MAP_SIZE.width;
  const dy = (next.y - first.y) * MAP_SIZE.height;

  if (Math.abs(dx) > Math.abs(dy)) {
    return dx > 0
      ? "Move right along the route."
      : "Move left along the route.";
  }

  return dy > 0
    ? "Move down along the route."
    : "Move up along the route.";
}

// Calculate a route from the current position to a destination.
function calculateRoute(position, destination) {
  if (!position || !destination) {
    return null;
  }

  const { nodes, edges, uniqueXs } = buildRoutingGraph();

  const startId = "CURRENT_POSITION";
  const goalId = "DESTINATION";

  addGraphNode(
    nodes,
    edges,
    startId,
    position.x,
    position.y
  );

  let goalPoint = null;

  if (destination.spaceId === "STAIRS") {
    goalPoint = nodes.get("STAIRS_TARGET");
  } else {
    const destinationDoor = DOORS.find(
      (door) => door.roomId === destination.spaceId
    );

    if (destinationDoor) {
      goalPoint = nodes.get(`DOOR_${destinationDoor.id}`);
    }
  }

  if (!goalPoint) {
    return null;
  }

  addGraphNode(
    nodes,
    edges,
    goalId,
    goalPoint.x,
    goalPoint.y
  );

  // The destination is connected to its actual entrance/target.
  connectGraphNodes(
    nodes,
    edges,
    goalId,
    goalPoint.id
  );

  const currentSpace = getSpaceFromPoint(position.x, position.y);

  // If the user is inside a room, route through that room's entrance.
  if (currentSpace.id === "STAIRS") {
    connectGraphNodes(
      nodes,
      edges,
      startId,
      nodes.has("STAIRS_ENTRY") ? "STAIRS_ENTRY" : "CORRIDOR_1255"
    );
  } else {
    const currentRoomDoor = DOORS.find(
      (door) => door.roomId === currentSpace.id
    );

    if (currentRoomDoor) {
      connectGraphNodes(
        nodes,
        edges,
        startId,
        `DOOR_${currentRoomDoor.id}`
      );
    } else {
      // In the corridor, connect to the nearest corridor point.
      // For unknown areas, this is an approximate starting connection.
      let nearestX = uniqueXs[0];
      let nearestDifference = Infinity;

      for (const x of uniqueXs) {
        const difference = Math.abs(
          position.x * MAP_SIZE.width - x
        );

        if (difference < nearestDifference) {
          nearestDifference = difference;
          nearestX = x;
        }
      }

      const nearestCorridorId = `CORRIDOR_${Math.round(nearestX)}`;

      connectGraphNodes(
        nodes,
        edges,
        startId,
        nearestCorridorId
      );
    }
  }

  const path = findAStarPath(
    nodes,
    edges,
    startId,
    goalId
  );

  if (!path || path.length === 0) {
    return null;
  }

  const route = path.map((point) => ({
    x: Number(point.x.toFixed(4)),
    y: Number(point.y.toFixed(4)),
  }));

  let routeDistance = 0;

  for (let i = 0; i < route.length - 1; i++) {
    routeDistance += distanceBetween(route[i], route[i + 1]);
  }

  return {
    points: route,
    destinationPosition: {
      x: Number(goalPoint.x.toFixed(4)),
      y: Number(goalPoint.y.toFixed(4)),
    },
    distance: Math.round(routeDistance),
    instruction: getRouteInstruction(route, destination.name),
  };
}

// ---------------------------------------------------------
// NAVIGATION EVALUATION
// ---------------------------------------------------------

function evaluateNavigation(deviceId, position) {
  const space = getSpaceFromPoint(position.x, position.y);
  const door = getNearestDoor(position.x, position.y);
  const destination = userDestinations.get(deviceId);

  let destinationReached = false;
  let navigationMessage = "Waiting for a destination";

  if (destination && door) {
    destinationReached = destination.doorId === door.id;

    navigationMessage = destinationReached
      ? `Destination reached: ${destination.name}`
      : "Continue following your route";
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
  } else if (destination) {
    navigationMessage = "Navigation in progress";
  } else if (space.id === "STAIRS") {
    navigationMessage = "Stairs area detected";
  } else if (space.id !== "OPEN_FLOOR") {
    navigationMessage = `${space.name} detected`;
  }

  const routeData =
    destination && !destinationReached
      ? calculateRoute(position, destination)
      : null;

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

    route: routeData?.points || [],
    destinationPosition: routeData?.destinationPosition || null,
    routeDistance: routeData?.distance ?? 0,
    nextInstruction: routeData?.instruction || (
      destinationReached
        ? `You have arrived at ${destination.name}.`
        : null
    ),
  };
}

// ---------------------------------------------------------
// BASIC ENDPOINTS
// ---------------------------------------------------------

app.get("/", (req, res) => {
  res.json({
    message: "Indoor Navigation Backend is running",
  });
});

// ---------------------------------------------------------
// BLE POSITION DETECTION
// ---------------------------------------------------------

app.post("/api/ble/detection", (req, res) => {
  const {
    device_id,
    beacons: detectedBeacons,
  } = req.body;

  if (!device_id || !Array.isArray(detectedBeacons)) {
    return res.status(400).json({
      error: "device_id and beacons array are required",
    });
  }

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

  const validBeacons = detectedBeacons.filter((beacon) => {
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

  let strongestBeacon = validBeacons[0];

  for (const beacon of validBeacons) {
    if (beacon.rssi > strongestBeacon.rssi) {
      strongestBeacon = beacon;
    }
  }

  let totalWeight = 0;
  let weightedX = 0;
  let weightedY = 0;

  for (const beacon of validBeacons) {
    const info = beacons[beacon.id];
    const weight = calculateWeight(beacon.rssi);

    totalWeight += weight;
    weightedX += info.x * weight;
    weightedY += info.y * weight;
  }

  let x = weightedX / totalWeight;
  let y = weightedY / totalWeight;

  x = clamp(x, 0.02, 0.98);
  y = clamp(y, 0.02, 0.98);

  const rawX = x;
  const rawY = y;

  const previousPosition = userPositions.get(device_id);

  if (
    validBeacons.length > 1 &&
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

  const space = getSpaceFromPoint(x, y);

  const currentPosition = {
    location: space.name,
    zone: space.type,
    source: "ble",

    x: Number(x.toFixed(4)),
    y: Number(y.toFixed(4)),

    beaconId: strongestBeacon.id,
    rssi: strongestBeacon.rssi,

    confidence: calculateConfidence(
      strongestBeacon.rssi,
      validBeacons.length
    ),

    mapMatched: false,
    lastSeenAt: Date.now(),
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

  userPositions.set(device_id, currentPosition);

  console.log(`\nPosition for ${device_id}:`);
  console.log("Strongest beacon:", strongestBeacon.id);
  console.log("Final map position:", {
    location: currentPosition.location,
    x: currentPosition.x,
    y: currentPosition.y,
    routePoints: currentPosition.route?.length || 0,
    destinationReached: currentPosition.destinationReached,
  });

  res.json({
    success: true,
    device_id,
    position: currentPosition,
  });
});

// ---------------------------------------------------------
// GET CURRENT POSITION
// ---------------------------------------------------------

app.get("/api/position/:deviceId", (req, res) => {
  const deviceId = req.params.deviceId;
  const position = userPositions.get(deviceId);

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
        route: [],
        destinationPosition: null,
      },
    });
  }

  const signalAgeMs = Date.now() - position.lastSeenAt;
  const signalStatus = signalAgeMs <= 10000 ? "active" : "lost";

  res.json({
    success: true,
    device_id: deviceId,
    position: {
      ...position,
      signalStatus,
      signalAgeMs,
    },
  });
});

// ---------------------------------------------------------
// MAP GEOMETRY
// ---------------------------------------------------------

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

// ---------------------------------------------------------
// SET NAVIGATION DESTINATION
// ---------------------------------------------------------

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

  // Immediately evaluate the existing position.
  // This prevents stale arrival status from a previous destination.
  const existingPosition = userPositions.get(deviceId);

  if (existingPosition) {
    const navigation = evaluateNavigation(
      deviceId,
      existingPosition
    );

    Object.assign(existingPosition, navigation);
    userPositions.set(deviceId, existingPosition);
  }

  const routeData = existingPosition
    ? calculateRoute(existingPosition, target)
    : null;

  res.json({
    success: true,
    message: `Navigation started to ${destination.name}`,
    destination: target,
    route: routeData?.points || [],
    destinationPosition: routeData?.destinationPosition || null,
    routeDistance: routeData?.distance ?? 0,
    nextInstruction: routeData?.instruction || null,
    routeAvailable: Boolean(routeData),
  });
});

// ---------------------------------------------------------
// CANCEL NAVIGATION
// ---------------------------------------------------------

app.delete("/api/navigation/:deviceId/destination", (req, res) => {
  const deviceId = req.params.deviceId;

  userDestinations.delete(deviceId);

  const position = userPositions.get(deviceId);

  if (position) {
    const navigation = evaluateNavigation(deviceId, position);
    Object.assign(position, navigation);
    userPositions.set(deviceId, position);
  }

  res.json({
    success: true,
    message: "Navigation cancelled",
  });
});

// ---------------------------------------------------------
// MANUAL / KEYBOARD POSITION UPDATE
// ---------------------------------------------------------

app.post("/api/position/:deviceId/manual", (req, res) => {
  const { deviceId } = req.params;
  const { x, y } = req.body;

  if (
    typeof x !== "number" ||
    typeof y !== "number" ||
    x < 0 ||
    x > 1 ||
    y < 0 ||
    y > 1
  ) {
    return res.status(400).json({
      success: false,
      error: "Valid normalized x and y coordinates are required",
    });
  }

  positionModes.set(deviceId, "keyboard");

  const previous = userPositions.get(deviceId);
  const space = getSpaceFromPoint(x, y);

  const position = {
    ...(previous || {}),

    x: Number(x.toFixed(4)),
    y: Number(y.toFixed(4)),

    location: space.name,
    zone: space.type,

    beaconId: "KEYBOARD_SIMULATION",
    rssi: null,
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

// ---------------------------------------------------------
// GET NAVIGATION STATUS AND A* ROUTE
// ---------------------------------------------------------

app.get("/api/navigation/:deviceId", (req, res) => {
  const deviceId = req.params.deviceId;
  const position = userPositions.get(deviceId);

  if (!position) {
    return res.json({
      success: true,
      position: null,
      message: "No position available",
      navigation: {
        destination: userDestinations.get(deviceId) || null,
        destinationReached: false,
        route: [],
        destinationPosition: null,
        routeDistance: 0,
        nextInstruction: null,
        message: "Waiting for position",
      },
    });
  }

  const destination = userDestinations.get(deviceId) || null;

  // Recalculate route from the latest position.
  const navigation = evaluateNavigation(deviceId, position);

  Object.assign(position, navigation);
  userPositions.set(deviceId, position);

  res.json({
    success: true,
    position,

    navigation: {
      destination,
      detectedDoor: position.detectedDoor || null,
      destinationReached: position.destinationReached || false,
      message: position.navigationMessage || "Waiting for position",
      space: position.space || null,

      route: position.route || [],
      destinationPosition: position.destinationPosition || null,
      routeDistance: position.routeDistance || 0,
      nextInstruction: position.nextInstruction || null,
    },
  });
});

// ---------------------------------------------------------
// POSITION MODE
// ---------------------------------------------------------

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

// ---------------------------------------------------------
// START SERVER
// ---------------------------------------------------------

app.listen(PORT, "0.0.0.0", () => {
  console.log(`Backend running on http://localhost:${PORT}`);
});
