import assert from "node:assert/strict";
import test from "node:test";
import {
  computeCropProjection,
  projectGeoPoint,
} from "../../studio/engine/cropFootprint.ts";
import type {
  DemCropQuery,
  RouteDemData,
  RoutePlacesResponse,
} from "../../studio/model/studioTypes.ts";
import {
  projectShowcasePlaces,
  resampleShowcaseDem,
} from "./showcaseDemCrop.ts";

const SAMPLE_ROUTE: [number, number][] = [
  [20.07, 49.20],
  [20.08, 49.19],
  [20.09, 49.18],
];

const BASE_CROP: DemCropQuery = {
  marginPct: 70,
  rotationDeg: 0,
  offsetXPct: 0,
  offsetYPct: 0,
  squareCrop: true,
};

function makeLinearSlopeDem(cols: number, rows: number): RouteDemData {
  const proj = computeCropProjection(SAMPLE_ROUTE, BASE_CROP)!;
  const elevationsM = new Float32Array(cols * rows);
  for (let r = 0; r < rows; r++) {
    const yM = (r / (rows - 1)) * proj.depthM;
    for (let c = 0; c < cols; c++) {
      const xM = (c / (cols - 1)) * proj.widthM;
      elevationsM[r * cols + c] = 1000 + 0.1 * xM + 0.2 * yM;
    }
  }
  // Put a lake square in the center of the base crop.
  const waterMask = new Uint8Array((cols - 1) * (rows - 1));
  for (let r = Math.floor(rows * 0.4); r < Math.floor(rows * 0.6); r++) {
    for (let c = Math.floor(cols * 0.4); c < Math.floor(cols * 0.6); c++) {
      waterMask[r * (cols - 1) + c] = 1;
    }
  }
  const routeXyM = new Float32Array(SAMPLE_ROUTE.length * 2);
  SAMPLE_ROUTE.forEach(([lon, lat], i) => {
    const [x, y] = projectGeoPoint(proj, lon, lat);
    routeXyM[i * 2] = x;
    routeXyM[i * 2 + 1] = y;
  });
  return {
    cols,
    rows,
    widthM: proj.widthM,
    depthM: proj.depthM,
    elevationsM,
    routeXyM,
    waterMask,
    demSourceUsed: "terrarium",
  };
}

test("resampleShowcaseDem accurately resamples rotated and square crops with water mask", () => {
  const baseDem = makeLinearSlopeDem(80, 80);
  const targetCrop: DemCropQuery = {
    marginPct: 18,
    rotationDeg: 35,
    offsetXPct: 5,
    offsetYPct: -5,
    squareCrop: false,
  };

  const resampled = resampleShowcaseDem(
    baseDem,
    SAMPLE_ROUTE,
    BASE_CROP,
    targetCrop,
    64,
  );

  assert.ok(resampled.cols >= 32 && resampled.cols <= 64);
  assert.ok(resampled.rows >= 32 && resampled.rows <= 64);
  assert.equal(resampled.routeXyM.length, SAMPLE_ROUTE.length * 2);
  assert.ok(resampled.waterMask !== null);
  const waterCells = resampled.waterMask!.reduce((acc, v) => acc + (v ? 1 : 0), 0);
  assert.ok(waterCells > 0, "expected resampled water mask to retain central lake");

  // Center of target crop should lie within the valid elevation range of the slope.
  const midIdx =
    Math.floor(resampled.rows / 2) * resampled.cols + Math.floor(resampled.cols / 2);
  const midElev = resampled.elevationsM[midIdx];
  assert.ok(midElev > 1100 && midElev < 3000, `unexpected center elevation: ${midElev}`);
});

test("projectShowcasePlaces reprojects POIs and filters out points outside crop", () => {
  const basePlaces: RoutePlacesResponse = {
    indexed: true,
    items: [
      {
        id: "inside",
        name: "Rysy",
        kind: "peak",
        elevation_m: 2499,
        lon: 20.08,
        lat: 49.19,
        x_m: 0,
        y_m: 0,
        distance_to_route_m: 0,
        on_route: true,
        importance: 130,
      },
      {
        id: "outside",
        name: "Far Peak",
        kind: "peak",
        elevation_m: 1500,
        lon: 21.5,
        lat: 50.5,
        x_m: 0,
        y_m: 0,
        distance_to_route_m: 50000,
        on_route: false,
        importance: 80,
      },
    ],
  };

  const projected = projectShowcasePlaces(basePlaces, SAMPLE_ROUTE, {
    marginPct: 15,
    rotationDeg: 0,
    offsetXPct: 0,
    offsetYPct: 0,
    squareCrop: false,
  });

  assert.equal(projected.items.length, 1);
  assert.equal(projected.items[0].id, "inside");
  assert.ok(projected.items[0].x_m > 0);
  assert.ok(projected.items[0].y_m > 0);
});
