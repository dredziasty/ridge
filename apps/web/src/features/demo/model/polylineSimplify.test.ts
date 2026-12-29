import assert from "node:assert/strict";
import test from "node:test";
import {
  computePolylineSpanKm,
  simplifyPolylineForDemo,
  simplifyPolylineRdp,
} from "./polylineSimplify.ts";

test("simplifyPolylineForDemo leaves short polylines intact and rounds to 6 decimals", () => {
  const input: [number, number][] = [
    [20.071051234, 49.201421234],
    [20.075709876, 49.190409876],
    [20.088461111, 49.179321111],
  ];
  const out = simplifyPolylineForDemo(input, 2000, 256 * 1024);
  assert.equal(out.length, 3);
  assert.deepEqual(out[0], [20.071051, 49.201421]);
  assert.deepEqual(out[2], [20.088461, 49.179321]);
});

test("simplifyPolylineForDemo enforces maxPoints cap while preserving endpoints and bends", () => {
  const dense: [number, number][] = [];
  for (let i = 0; i <= 5000; i++) {
    const t = i / 5000;
    const lon = 20.0 + t * 0.1;
    const lat = 49.2 + Math.sin(t * Math.PI * 4) * 0.015;
    dense.push([lon, lat]);
  }

  const out = simplifyPolylineForDemo(dense, 300, 256 * 1024);
  assert.ok(out.length <= 300, `expected <= 300 points, got ${out.length}`);
  assert.ok(out.length >= 20, `expected detailed curve, got ${out.length}`);
  assert.deepEqual(out[0], [20, 49.2]);
  assert.deepEqual(out[out.length - 1], [20.1, 49.2]);
});

test("simplifyPolylineForDemo respects tight byte budget below maxPoints", () => {
  const dense: [number, number][] = Array.from({ length: 400 }, (_, i) => [
    19.5 + i * 0.0002,
    49.5 + Math.cos(i * 0.2) * 0.004,
  ]);

  // 1024 bytes overhead + 24 bytes/coord -> 3000 bytes allows ~82 coords.
  const out = simplifyPolylineForDemo(dense, 2000, 3000);
  const serializedLen = JSON.stringify({ coordinates: out }).length;
  assert.ok(out.length <= 82);
  assert.ok(serializedLen < 3000);
});

test("simplifyPolylineRdp handles collinear points cleanly", () => {
  const line: [number, number][] = Array.from({ length: 100 }, (_, i) => [
    20.0 + i * 0.001,
    49.2 + i * 0.001,
  ]);
  const simplified = simplifyPolylineRdp(line, 1e-6);
  assert.equal(simplified.length, 2);
  assert.deepEqual(simplified[0], line[0]);
  assert.deepEqual(simplified[1], line[99]);
});

test("computePolylineSpanKm computes realistic metric bounding span", () => {
  // ~0.1 deg latitude is ~11.12 km.
  const spanKm = computePolylineSpanKm([
    [20.0, 49.2],
    [20.0, 49.3],
  ]);
  assert.ok(spanKm > 10.9 && spanKm < 11.3, `unexpected spanKm: ${spanKm}`);
});
