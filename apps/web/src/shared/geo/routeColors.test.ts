import assert from "node:assert/strict";
import test from "node:test";
import {
  DEFAULT_DISPLAY_ROUTE_COLOR,
  DEFAULT_PLANNING_ROUTE_COLOR,
  MAP_SEMANTIC_COLORS,
  poiSemanticColor,
  ROUTE_COLORS,
  sanitizeHexColor,
} from "./routeColors.ts";

test("sanitizeHexColor normalizes valid hex colors and falls back on malformed values", () => {
  assert.equal(
    sanitizeHexColor(" #0EA5E9 ", DEFAULT_DISPLAY_ROUTE_COLOR),
    "#0ea5e9",
  );
  assert.equal(
    sanitizeHexColor("#12345", DEFAULT_PLANNING_ROUTE_COLOR),
    DEFAULT_PLANNING_ROUTE_COLOR,
  );
  assert.equal(
    sanitizeHexColor("red", DEFAULT_DISPLAY_ROUTE_COLOR),
    DEFAULT_DISPLAY_ROUTE_COLOR,
  );
  assert.equal(
    sanitizeHexColor(null, DEFAULT_PLANNING_ROUTE_COLOR),
    DEFAULT_PLANNING_ROUTE_COLOR,
  );
});

test("ROUTE_COLORS includes both default colors in the curated palette", () => {
  const values: readonly string[] = ROUTE_COLORS.map((c) => c.value);
  assert.ok(values.includes(DEFAULT_DISPLAY_ROUTE_COLOR));
  assert.ok(values.includes(DEFAULT_PLANNING_ROUTE_COLOR));
});

test("poiSemanticColor maps POI kinds to unified Ridge semantic tokens", () => {
  assert.equal(poiSemanticColor("peak"), MAP_SEMANTIC_COLORS.warning);
  assert.equal(poiSemanticColor("saddle"), MAP_SEMANTIC_COLORS.success);
  assert.equal(poiSemanticColor("hut"), MAP_SEMANTIC_COLORS.info);
});
