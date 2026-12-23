import assert from "node:assert/strict";
import test from "node:test";
import {
  buildCropFromInlayOptions,
  buildDemCacheKey,
  buildExportFilename,
  computeExportMaxGrid,
  exportMimeType,
  isDemSufficientForExport,
  MAX_EXPORT_GRID_POINTS,
  MIN_EXPORT_GRID_POINTS,
  sanitizeExportSlug,
} from "./exportMeta.ts";

test("sanitizeExportSlug matches server transliteration, truncation, and fallback rules", () => {
  assert.equal(
    sanitizeExportSlug("Śnieżka — Źródlana Łąka (1603m)!"),
    "sniezka-zrodlana-laka-1603m",
  );
  assert.equal(sanitizeExportSlug("ĄĆĘŁŃÓŚŹŻ"), "acelnoszz");
  assert.equal(sanitizeExportSlug(""), "ridge-route");
  assert.equal(sanitizeExportSlug(null), "ridge-route");
  assert.equal(sanitizeExportSlug("   ---   "), "ridge-route");
  assert.equal(sanitizeExportSlug("🏔️✨"), "ridge-route");
  assert.equal(sanitizeExportSlug("a".repeat(90)).length, 64);
});

test("buildExportFilename formats STL, 3MF, ZIP, and tolerance-test filenames consistently", () => {
  assert.equal(
    buildExportFilename("base-stl", "Rysy z Morskiego Oka"),
    "rysy-z-morskiego-oka-mapa.stl",
  );
  assert.equal(
    buildExportFilename("insert-stl", "Rysy z Morskiego Oka"),
    "rysy-z-morskiego-oka-trasa.stl",
  );
  assert.equal(
    buildExportFilename("base-3mf", "Śnieżka"),
    "sniezka-mapa.3mf",
  );
  assert.equal(
    buildExportFilename("bundle-zip", "Babia Góra"),
    "babia-gora-ridge.zip",
  );
  assert.equal(
    buildExportFilename("base-stl", null),
    "ridge-route-mapa.stl",
  );
  assert.equal(
    buildExportFilename("tolerance-test", "Ignored Route"),
    "ridge-test-pasowania-25x25.stl",
  );
});

test("exportMimeType returns accurate MIME types for each export format", () => {
  assert.equal(exportMimeType("base-stl"), "model/stl");
  assert.equal(exportMimeType("insert-stl"), "model/stl");
  assert.equal(exportMimeType("tolerance-test"), "model/stl");
  assert.equal(exportMimeType("base-3mf"), "model/3mf");
  assert.equal(exportMimeType("bundle-zip"), "application/zip");
});

test("computeExportMaxGrid mirrors server formula and clamps to WASM DEM bounds", () => {
  assert.equal(computeExportMaxGrid(110), 315);
  assert.equal(computeExportMaxGrid(50), 144);
  assert.equal(computeExportMaxGrid(150), MAX_EXPORT_GRID_POINTS);
  assert.equal(computeExportMaxGrid(5), MIN_EXPORT_GRID_POINTS);
  assert.equal(computeExportMaxGrid(Number.NaN), MAX_EXPORT_GRID_POINTS);
});

test("buildCropFromInlayOptions forces squareCrop for circular and hexagonal shapes", () => {
  const base = {
    margin_pct: 15,
    rotation_deg: 25,
    offset_x_pct: -5,
    offset_y_pct: 10,
    square_crop: false,
  };

  assert.equal(
    buildCropFromInlayOptions({ ...base, shape: "rectangle" }).squareCrop,
    false,
  );
  assert.equal(
    buildCropFromInlayOptions({ ...base, shape: "rounded_rect" }).squareCrop,
    false,
  );
  assert.equal(
    buildCropFromInlayOptions({ ...base, shape: "circle" }).squareCrop,
    true,
  );
  assert.equal(
    buildCropFromInlayOptions({ ...base, shape: "hexagon" }).squareCrop,
    true,
  );
});

test("buildDemCacheKey and isDemSufficientForExport gate DEM reuse accurately", () => {
  const crop = {
    marginPct: 15,
    rotationDeg: 0,
    offsetXPct: 0,
    offsetYPct: 0,
    squareCrop: false,
  };
  const keyAuto = buildDemCacheKey("route-1", crop, "auto");
  const keyTerrarium = buildDemCacheKey("route-1", crop, "terrarium");
  assert.notEqual(keyAuto, keyTerrarium);
  assert.equal(buildDemCacheKey("route-1", crop), keyAuto);

  assert.equal(isDemSufficientForExport({ cols: 220, rows: 165 }, 220), true);
  assert.equal(isDemSufficientForExport({ cols: 220, rows: 165 }, 315), false);
  assert.equal(isDemSufficientForExport({ cols: 240, rows: 315 }, 315), true);
});
