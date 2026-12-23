import assert from "node:assert/strict";
import test from "node:test";
import type {
  ColorOptions,
  InlayOptions,
  MaterialPalette,
  RouteDemData,
} from "../model/studioTypes.ts";
import { attachProjectedPeakMarkers } from "./cropFootprint.ts";
import {
  buildExportSuccessFrame,
  createExport3mfRequest,
  createExportBundleRequest,
  createExportStlPartRequest,
  createToleranceTestRequest,
  extractExportResponseBytes,
  toTransferableBytes,
} from "./workerFraming.ts";

const SAMPLE_INLAY: InlayOptions = {
  size_mm: 110,
  base_mm: 5.0,
  z_scale: 1.5,
  margin_pct: 15,
  insert_width_mm: 2.4,
  clearance_mm: 0.2,
  protrude_mm: 0.6,
  magnet_enabled: true,
  mount_type: "magnet_center",
  magnet_diameter_mm: 10,
  magnet_depth_mm: 2.2,
  shape: "rectangle",
  corner_radius_mm: 8,
  keychain_hole_enabled: false,
  keychain_hole_diameter_mm: 4.5,
  rotation_deg: 0,
  offset_x_pct: 0,
  offset_y_pct: 0,
  square_crop: false,
  label: {
    enabled: false,
    title: "",
    subtitle: "",
    placement: "front_plaque",
    font_size_mm: 5.5,
    depth_mm: 0.8,
  },
  peak_markers: {
    enabled: false,
    style: "cone",
    height_mm: 2.4,
    size_mm: 2.6,
    points_local_m: [],
    points_geo: [],
  },
};

const SAMPLE_COLORS: ColorOptions = {
  enable_rock: true,
  rock_min_elevation_m: 1550,
  rock_min_slope_deg: 30,
  enable_water: true,
  water_level_pct: 0,
  color_depth_mm: 1.2,
};

const SAMPLE_PALETTE: MaterialPalette = {
  terrain: "#5f7a54",
  rock: "#8e949e",
  water: "#3b82f6",
  label: "#f8fafc",
};

function makeSampleDem(): RouteDemData {
  return {
    cols: 32,
    rows: 32,
    widthM: 1000,
    depthM: 1000,
    elevationsM: new Float32Array(32 * 32),
    routeXyM: new Float32Array([100, 100, 900, 900]),
    waterMask: new Uint8Array(31 * 31),
    demSourceUsed: "gugik",
  };
}

test("request builders frame export-stl-part, export-3mf, export-bundle, and tolerance-test messages", () => {
  const dem = makeSampleDem();

  const stlReq = createExportStlPartRequest(1, "base", SAMPLE_INLAY, dem);
  assert.equal(stlReq.type, "export-stl-part");
  assert.equal(stlReq.requestId, 1);
  assert.equal(stlReq.part, "base");
  assert.equal(stlReq.dem, dem);

  const stlWithoutDem = createExportStlPartRequest(2, "insert", SAMPLE_INLAY);
  assert.equal(stlWithoutDem.part, "insert");
  assert.equal("dem" in stlWithoutDem, false);

  const mfReq = createExport3mfRequest(
    3,
    "Śnieżka",
    SAMPLE_INLAY,
    SAMPLE_COLORS,
    SAMPLE_PALETTE,
    dem,
  );
  assert.equal(mfReq.type, "export-3mf");
  assert.equal(mfReq.routeName, "Śnieżka");
  assert.equal(mfReq.palette.water, SAMPLE_PALETTE.water);
  assert.equal(mfReq.dem, dem);

  const bundleReq = createExportBundleRequest(
    4,
    "Rysy",
    true,
    SAMPLE_INLAY,
    SAMPLE_COLORS,
    SAMPLE_PALETTE,
    dem,
  );
  assert.equal(bundleReq.type, "export-bundle");
  assert.equal(bundleReq.multicolor, true);
  assert.equal(bundleReq.routeName, "Rysy");

  const tolReq = createToleranceTestRequest(5, SAMPLE_INLAY);
  assert.equal(tolReq.type, "build-tolerance-test");
  assert.equal(tolReq.requestId, 5);
});

test("toTransferableBytes preserves standalone buffers and copies subarray views safely", () => {
  const standalone = new Uint8Array([1, 2, 3, 4]);
  const kept = toTransferableBytes(standalone);
  assert.equal(kept, standalone);
  assert.equal(kept.buffer, standalone.buffer);

  const parent = new Uint8Array([10, 20, 30, 40, 50, 60]);
  const sliceView = parent.subarray(1, 5);
  const detachedSafe = toTransferableBytes(sliceView);
  assert.notEqual(detachedSafe.buffer, parent.buffer);
  assert.equal(detachedSafe.byteOffset, 0);
  assert.equal(detachedSafe.byteLength, 4);
  assert.deepEqual([...detachedSafe], [20, 30, 40, 50]);
});

test("buildExportSuccessFrame and extractExportResponseBytes round-trip transferable export payloads", () => {
  const payload = new Uint8Array([0x50, 0x4b, 0x03, 0x04]);

  for (const responseType of [
    "export-stl-part-result",
    "export-3mf-result",
    "export-bundle-result",
    "tolerance-test-result",
  ] as const) {
    const view = new Uint8Array(new Uint8Array([0, ...payload, 0]).buffer, 1, payload.length);
    const frame = buildExportSuccessFrame(responseType, 42, view);

    assert.equal(frame.message.type, responseType);
    assert.equal(frame.message.requestId, 42);
    assert.equal(frame.transfer.length, 1);

    const extracted = extractExportResponseBytes(frame.message, responseType);
    assert.equal(extracted.ok, true);
    if (extracted.ok) {
      assert.equal(extracted.bytes.buffer, frame.transfer[0]);
      assert.deepEqual([...extracted.bytes], [...payload]);
    }
  }
});

test("extractExportResponseBytes surfaces worker errors and rejects mismatched response types", () => {
  const errRes = extractExportResponseBytes(
    { type: "error", requestId: 7, message: "WASM OOM guardrail" },
    "export-bundle-result",
  );
  assert.deepEqual(errRes, { ok: false, error: "WASM OOM guardrail" });

  const mismatchRes = extractExportResponseBytes(
    { type: "export-3mf-result", requestId: 8, bytes: new Uint8Array([1, 2]) },
    "export-stl-part-result",
  );
  assert.equal(mismatchRes.ok, false);
  if (!mismatchRes.ok) {
    assert.ok(mismatchRes.error.includes("export-3mf-result"));
  }
});

test("attachProjectedPeakMarkers projects geographic peaks into local DEM coordinates", () => {
  const routeCoords: [number, number][] = [
    [15.72, 50.72],
    [15.74, 50.74],
    [15.76, 50.76],
  ];
  const optsWithPeaks: InlayOptions = {
    ...SAMPLE_INLAY,
    peak_markers: {
      ...SAMPLE_INLAY.peak_markers,
      enabled: true,
      points_geo: [
        {
          id: "peak-sniezka",
          name: "Śnieżka",
          lon: 15.74,
          lat: 50.74,
          elevation_m: 1603,
        },
      ],
    },
  };
  const projected = attachProjectedPeakMarkers(optsWithPeaks, routeCoords, {
    marginPct: 15,
    rotationDeg: 0,
    offsetXPct: 0,
    offsetYPct: 0,
    squareCrop: false,
  });

  assert.equal(projected.peak_markers.points_local_m.length, 1);
  const [x, y] = projected.peak_markers.points_local_m[0];
  assert.ok(Number.isFinite(x) && x > 0);
  assert.ok(Number.isFinite(y) && y > 0);
});
