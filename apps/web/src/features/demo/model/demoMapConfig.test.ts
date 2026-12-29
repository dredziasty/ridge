import assert from "node:assert/strict";
import test from "node:test";
import { resolveActiveBasemapId } from "../../../shared/geo/mapStyles.ts";
import { buildTileTransformRequest } from "../../../shared/geo/tileTransform.ts";
import { DEMO_MAP_CONFIG } from "./demoMapConfig.ts";

test("DEMO_MAP_CONFIG uses direct public HTTPS basemaps and DEM without backend tile proxy URLs", () => {
  assert.ok(DEMO_MAP_CONFIG.basemaps.length >= 3);

  const ids = new Set<string>();
  for (const basemap of DEMO_MAP_CONFIG.basemaps) {
    assert.ok(!ids.has(basemap.id), `duplicate basemap id: ${basemap.id}`);
    ids.add(basemap.id);
    assert.equal(basemap.enabled, true);
    assert.equal(basemap.kind, "raster");
    assert.ok(
      basemap.url.startsWith("https://"),
      `basemap ${basemap.id} must use direct https://`,
    );
    assert.ok(
      !basemap.url.includes("/api/tiles") && !basemap.url.includes("/tiles?url="),
      `basemap ${basemap.id} must not reference backend tile proxy`,
    );
    assert.ok(
      basemap.url.includes("{z}") &&
        basemap.url.includes("{x}") &&
        basemap.url.includes("{y}"),
      `basemap ${basemap.id} must include {z}/{x}/{y} placeholders`,
    );
    assert.ok(basemap.tile_size === 256 || basemap.tile_size === 512);
    assert.ok(basemap.max_zoom >= 1 && basemap.max_zoom <= 22);
    assert.ok(basemap.attribution.trim().length > 0);
  }

  for (const [label, url] of [
    ["dem_url", DEMO_MAP_CONFIG.dem_url],
    ["hiking_overlay_url", DEMO_MAP_CONFIG.hiking_overlay_url],
    ["mtb_overlay_url", DEMO_MAP_CONFIG.mtb_overlay_url],
  ] as const) {
    assert.ok(url.startsWith("https://"), `${label} must use direct https://`);
    assert.ok(
      !url.includes("/api/tiles") && !url.includes("/tiles?url="),
      `${label} must not reference backend tile proxy`,
    );
    assert.ok(
      url.includes("{z}") && url.includes("{x}") && url.includes("{y}"),
      `${label} must include {z}/{x}/{y} placeholders`,
    );
  }
});

test("DEMO_MAP_CONFIG pairs cleanly with demo tile transform bypass and basemap fallback", () => {
  const demoTransform = buildTileTransformRequest("/api", false);
  for (const basemap of DEMO_MAP_CONFIG.basemaps) {
    const sampleUrl = basemap.url
      .replace("{z}", "12")
      .replace("{x}", "2275")
      .replace("{y}", "1400");
    assert.equal(demoTransform(sampleUrl), undefined);
  }

  const sampleDemUrl = DEMO_MAP_CONFIG.dem_url
    .replace("{z}", "12")
    .replace("{x}", "2275")
    .replace("{y}", "1400");
  assert.equal(demoTransform(sampleDemUrl), undefined);

  assert.equal(resolveActiveBasemapId("freemap", DEMO_MAP_CONFIG), "freemap");
  assert.equal(
    resolveActiveBasemapId("nonexistent-provider", DEMO_MAP_CONFIG),
    DEMO_MAP_CONFIG.basemaps[0].id,
  );
});
