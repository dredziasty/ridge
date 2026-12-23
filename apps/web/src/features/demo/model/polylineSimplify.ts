import { haversineDistanceM } from "../../../shared/geo/distance.ts";

const DEFAULT_MAX_POINTS = 2000;
const DEFAULT_MAX_BODY_BYTES = 256 * 1024;
/** Conservative headroom for JSON envelope fields (`margin_pct`, etc.) around `coordinates`. */
const TERRAIN_JSON_OVERHEAD_BYTES = 1024;
/** Worst-case bytes per `[lon,lat],` tuple after 6-decimal rounding. */
const MAX_BYTES_PER_COORD = 24;

function roundCoord6(coord: [number, number]): [number, number] {
  return [
    Math.round(coord[0] * 1_000_000) / 1_000_000,
    Math.round(coord[1] * 1_000_000) / 1_000_000,
  ];
}

function pointToSegmentDistSq(
  p: [number, number],
  a: [number, number],
  b: [number, number],
): number {
  const abx = b[0] - a[0];
  const aby = b[1] - a[1];
  const abLenSq = abx * abx + aby * aby;
  if (abLenSq <= 1e-18) {
    const dx = p[0] - a[0];
    const dy = p[1] - a[1];
    return dx * dx + dy * dy;
  }
  const t = Math.max(
    0,
    Math.min(1, ((p[0] - a[0]) * abx + (p[1] - a[1]) * aby) / abLenSq),
  );
  const dx = p[0] - (a[0] + t * abx);
  const dy = p[1] - (a[1] + t * aby);
  return dx * dx + dy * dy;
}

/**
 * Iterative Ramer-Douglas-Peucker simplification preserving first and last points.
 */
export function simplifyPolylineRdp(
  coords: [number, number][],
  toleranceDeg: number,
): [number, number][] {
  if (coords.length <= 2 || toleranceDeg <= 0) {
    return coords.slice();
  }
  const tolSq = toleranceDeg * toleranceDeg;
  const keep = new Uint8Array(coords.length);
  keep[0] = 1;
  keep[coords.length - 1] = 1;

  const stack: Array<[number, number]> = [[0, coords.length - 1]];
  while (stack.length > 0) {
    const pair = stack.pop()!;
    const start = pair[0];
    const end = pair[1];
    if (end <= start + 1) continue;

    let maxDistSq = -1;
    let maxIdx = start;
    for (let i = start + 1; i < end; i++) {
      const dSq = pointToSegmentDistSq(coords[i], coords[start], coords[end]);
      if (dSq > maxDistSq) {
        maxDistSq = dSq;
        maxIdx = i;
      }
    }

    if (maxDistSq > tolSq && maxIdx > start && maxIdx < end) {
      keep[maxIdx] = 1;
      stack.push([start, maxIdx], [maxIdx, end]);
    }
  }

  const out: [number, number][] = [];
  for (let i = 0; i < coords.length; i++) {
    if (keep[i]) out.push(coords[i]);
  }
  return out;
}

/**
 * Computes the bounding-box spatial span (km) of a polyline matching
 * `validate_terrain_polyline` in `apps/server/src/demo/service.rs`.
 */
export function computePolylineSpanKm(coords: [number, number][]): number {
  if (coords.length < 2) return 0;
  let minLon = Number.POSITIVE_INFINITY;
  let maxLon = Number.NEGATIVE_INFINITY;
  let minLat = Number.POSITIVE_INFINITY;
  let maxLat = Number.NEGATIVE_INFINITY;

  for (const [lon, lat] of coords) {
    if (!Number.isFinite(lon) || !Number.isFinite(lat)) continue;
    if (lon < minLon) minLon = lon;
    if (lon > maxLon) maxLon = lon;
    if (lat < minLat) minLat = lat;
    if (lat > maxLat) maxLat = lat;
  }
  if (!Number.isFinite(minLon)) return 0;

  const midLat = 0.5 * (minLat + maxLat);
  const midLon = 0.5 * (minLon + maxLon);
  const widthM = haversineDistanceM([minLon, midLat], [maxLon, midLat]);
  const heightM = haversineDistanceM([midLon, minLat], [midLon, maxLat]);
  return Math.max(widthM, heightM) / 1000;
}

/**
 * Simplifies and rounds a polyline before `POST /demo/terrain` so it stays
 * strictly within both `maxPoints` and `maxBodyBytes` while preserving shape
 * and exact start/end coordinates.
 */
export function simplifyPolylineForDemo(
  coords: [number, number][],
  maxPoints = DEFAULT_MAX_POINTS,
  maxBodyBytes = DEFAULT_MAX_BODY_BYTES,
): [number, number][] {
  const valid = coords
    .filter(([lon, lat]) => Number.isFinite(lon) && Number.isFinite(lat))
    .map(roundCoord6);

  const byteBudgetPoints = Math.max(
    2,
    Math.floor(
      Math.max(0, maxBodyBytes - TERRAIN_JSON_OVERHEAD_BYTES) /
        MAX_BYTES_PER_COORD,
    ),
  );
  const effectiveCap = Math.max(2, Math.min(Math.floor(maxPoints), byteBudgetPoints));

  if (valid.length <= effectiveCap) {
    return valid;
  }

  // Binary search an RDP tolerance that lands at or below `effectiveCap` while
  // keeping as much geometric detail as possible.
  let minLon = valid[0][0];
  let maxLon = valid[0][0];
  let minLat = valid[0][1];
  let maxLat = valid[0][1];
  for (const [lon, lat] of valid) {
    if (lon < minLon) minLon = lon;
    if (lon > maxLon) maxLon = lon;
    if (lat < minLat) minLat = lat;
    if (lat > maxLat) maxLat = lat;
  }
  const diag = Math.hypot(maxLon - minLon, maxLat - minLat);

  let best = valid;
  if (diag > 1e-9) {
    let low = 0;
    let high = diag;
    for (let iter = 0; iter < 18; iter++) {
      const mid = (low + high) * 0.5;
      const candidate = simplifyPolylineRdp(valid, mid);
      if (candidate.length <= effectiveCap) {
        best = candidate;
        high = mid;
      } else {
        low = mid;
      }
    }
  }

  if (best.length <= effectiveCap) {
    return best;
  }

  // Uniform index fallback if collinear/identical points resist RDP.
  const sampled: [number, number][] = [];
  const step = (best.length - 1) / (effectiveCap - 1);
  for (let i = 0; i < effectiveCap; i++) {
    const idx = i === effectiveCap - 1 ? best.length - 1 : Math.round(i * step);
    sampled.push(best[idx]);
  }
  return sampled;
}
