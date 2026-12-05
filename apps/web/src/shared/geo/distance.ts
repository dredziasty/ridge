const EARTH_RADIUS_M = 6_371_000;

export function haversineDistanceM(
  a: [number, number],
  b: [number, number],
): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(b[1] - a[1]);
  const dLon = toRad(b[0] - a[0]);
  const lat1 = toRad(a[1]);
  const lat2 = toRad(b[1]);
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLon / 2) ** 2;
  return 2 * EARTH_RADIUS_M * Math.asin(Math.min(1, Math.sqrt(h)));
}

export function buildCumulativeDistancesM(
  coords: [number, number][],
): number[] {
  if (coords.length === 0) return [];
  const cum = new Array<number>(coords.length);
  cum[0] = 0;
  for (let i = 1; i < coords.length; i++) {
    cum[i] = cum[i - 1] + haversineDistanceM(coords[i - 1], coords[i]);
  }
  return cum;
}

export function sampleCoordAtDistance(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  targetDistanceM: number,
): [number, number] | null {
  const n = coords.length;
  if (n === 0 || cumulativeDistancesM.length !== n) return null;
  if (n === 1 || targetDistanceM <= 0) return coords[0];
  const total = cumulativeDistancesM[n - 1];
  if (targetDistanceM >= total) return coords[n - 1];

  let lo = 0;
  let hi = n - 1;
  while (lo + 1 < hi) {
    const mid = (lo + hi) >> 1;
    if (cumulativeDistancesM[mid] <= targetDistanceM) {
      lo = mid;
    } else {
      hi = mid;
    }
  }

  const d0 = cumulativeDistancesM[lo];
  const d1 = cumulativeDistancesM[hi];
  const span = d1 - d0;
  if (span <= 1e-6) return coords[lo];
  const t = (targetDistanceM - d0) / span;
  return [
    coords[lo][0] + (coords[hi][0] - coords[lo][0]) * t,
    coords[lo][1] + (coords[hi][1] - coords[lo][1]) * t,
  ];
}

export function findNearestDistanceOnRoute(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  totalProfileM: number,
  targetLngLat: [number, number],
): number | null {
  const n = coords.length;
  if (n < 2 || cumulativeDistancesM.length !== n || totalProfileM <= 0) {
    return null;
  }

  const totalCoordsM = cumulativeDistancesM[n - 1];
  if (totalCoordsM <= 0) return null;

  const cosLat = Math.cos((targetLngLat[1] * Math.PI) / 180);
  const px = targetLngLat[0] * cosLat;
  const py = targetLngLat[1];

  let bestDistSq = Number.POSITIVE_INFINITY;
  let bestCumM = 0;

  for (let i = 0; i < n - 1; i++) {
    const ax = coords[i][0] * cosLat;
    const ay = coords[i][1];
    const bx = coords[i + 1][0] * cosLat;
    const by = coords[i + 1][1];

    const abx = bx - ax;
    const aby = by - ay;
    const abLenSq = abx * abx + aby * aby;
    const t =
      abLenSq > 1e-18
        ? Math.max(
            0,
            Math.min(1, ((px - ax) * abx + (py - ay) * aby) / abLenSq),
          )
        : 0;

    const dx = px - (ax + t * abx);
    const dy = py - (ay + t * aby);
    const distSq = dx * dx + dy * dy;

    if (distSq < bestDistSq) {
      bestDistSq = distSq;
      const segLen = cumulativeDistancesM[i + 1] - cumulativeDistancesM[i];
      bestCumM = cumulativeDistancesM[i] + t * segLen;
    }
  }

  return (bestCumM / totalCoordsM) * totalProfileM;
}

export function findWaypointInsertIndex(
  coords: [number, number][],
  waypoints: [number, number][],
  targetCoord: [number, number],
): number {
  if (coords.length < 2) return waypoints.length - 1;
  const nearestCoordIdx = (pt: [number, number], startFrom = 0): number => {
    let bestIdx = startFrom;
    let bestDist = Number.POSITIVE_INFINITY;
    for (let i = startFrom; i < coords.length; i++) {
      const d = haversineDistanceM(coords[i], pt);
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    return bestIdx;
  };

  const wpIndices: number[] = [];
  let cursor = 0;
  for (const wp of waypoints) {
    const idx = nearestCoordIdx(wp, cursor);
    wpIndices.push(idx);
    cursor = idx;
  }

  const clickIdx = nearestCoordIdx(targetCoord, 0);
  let insertIdx = 1;
  for (let i = 0; i < wpIndices.length - 1; i++) {
    if (clickIdx >= wpIndices[i]) insertIdx = i + 1;
  }
  return insertIdx;
}
