import {
  buildCumulativeDistancesM,
  findNearestDistanceOnRoute,
  sampleCoordAtDistance,
} from "./distance";
import {
  sampleElevationAtDistance,
  type ElevationSample,
} from "./elevationStats";

export interface TrimmedRouteResult {
  coords: [number, number][];
  waypoints: [number, number][];
  distanceKm: number;
  elevationProfile: ElevationSample[] | null;
  trackTimestamps: (number | null)[] | null;
}

function sampleTimestampAtDistance(
  timestamps: (number | null)[],
  cumulativeDistancesM: number[],
  targetM: number,
): number | null {
  const n = timestamps.length;
  if (n === 0 || cumulativeDistancesM.length !== n) return null;
  if (targetM <= 0) return timestamps[0];
  if (targetM >= cumulativeDistancesM[n - 1]) return timestamps[n - 1];
  let lo = 0;
  let hi = n - 1;
  while (lo + 1 < hi) {
    const mid = (lo + hi) >> 1;
    if (cumulativeDistancesM[mid] <= targetM) lo = mid;
    else hi = mid;
  }
  const t0 = timestamps[lo];
  const t1 = timestamps[hi];
  if (t0 === null && t1 === null) return null;
  if (t0 === null) return t1;
  if (t1 === null) return t0;
  const span = cumulativeDistancesM[hi] - cumulativeDistancesM[lo];
  if (span <= 1e-6) return t0;
  const frac = (targetM - cumulativeDistancesM[lo]) / span;
  return Math.round(t0 + (t1 - t0) * frac);
}

function sliceCoordsAndTimestampsByDistanceM(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  startM: number,
  endM: number,
  timestamps?: (number | null)[] | null,
): { coords: [number, number][]; timestamps: (number | null)[] | null } {
  if (coords.length < 2 || cumulativeDistancesM.length !== coords.length) {
    return { coords: [], timestamps: null };
  }
  const totalM = cumulativeDistancesM[cumulativeDistancesM.length - 1];
  const s = Math.max(0, Math.min(totalM, startM));
  const e = Math.max(s, Math.min(totalM, endM));
  if (e - s < 1e-3) return { coords: [], timestamps: null };

  const startCoord = sampleCoordAtDistance(coords, cumulativeDistancesM, s);
  const endCoord = sampleCoordAtDistance(coords, cumulativeDistancesM, e);
  if (!startCoord || !endCoord) return { coords: [], timestamps: null };

  const hasTs = Boolean(timestamps && timestamps.length === coords.length);
  const out: [number, number][] = [startCoord];
  const outTs: (number | null)[] | null = hasTs && timestamps
    ? [sampleTimestampAtDistance(timestamps, cumulativeDistancesM, s)]
    : null;

  for (let i = 0; i < coords.length; i++) {
    const d = cumulativeDistancesM[i];
    if (d > s + 1e-3 && d < e - 1e-3) {
      out.push(coords[i]);
      if (outTs && timestamps) outTs.push(timestamps[i]);
    }
  }
  const last = out[out.length - 1];
  if (
    Math.abs(last[0] - endCoord[0]) > 1e-7 ||
    Math.abs(last[1] - endCoord[1]) > 1e-7
  ) {
    out.push(endCoord);
    if (outTs && timestamps) {
      outTs.push(sampleTimestampAtDistance(timestamps, cumulativeDistancesM, e));
    }
  }
  return {
    coords: out,
    timestamps: outTs && outTs.some((t) => t !== null) ? outTs : null,
  };
}

function sliceCoordsByDistanceM(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  startM: number,
  endM: number,
): [number, number][] {
  return sliceCoordsAndTimestampsByDistanceM(
    coords,
    cumulativeDistancesM,
    startM,
    endM,
  ).coords;
}

export function splitRouteCoordsForTrimPreview(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  totalReferenceM: number,
  startRefM: number,
  endRefM: number,
): {
  kept: [number, number][];
  headDiscarded: [number, number][];
  tailDiscarded: [number, number][];
} {
  const totalCoordsM = cumulativeDistancesM.at(-1) ?? 0;
  if (coords.length < 2 || totalCoordsM <= 0 || totalReferenceM <= 0) {
    return { kept: coords, headDiscarded: [], tailDiscarded: [] };
  }
  const scale = totalCoordsM / totalReferenceM;
  const sCoords = Math.max(0, Math.min(totalCoordsM, startRefM * scale));
  const eCoords = Math.max(sCoords, Math.min(totalCoordsM, endRefM * scale));

  return {
    headDiscarded:
      sCoords > 1
        ? sliceCoordsByDistanceM(coords, cumulativeDistancesM, 0, sCoords)
        : [],
    kept: sliceCoordsByDistanceM(coords, cumulativeDistancesM, sCoords, eCoords),
    tailDiscarded:
      totalCoordsM - eCoords > 1
        ? sliceCoordsByDistanceM(
            coords,
            cumulativeDistancesM,
            eCoords,
            totalCoordsM,
          )
        : [],
  };
}

export function trimRouteByDistance(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  waypoints: [number, number][],
  profile: ElevationSample[] | null,
  startRefM: number,
  endRefM: number,
  isGpxTrack: boolean,
  trackTimestamps?: (number | null)[] | null,
): TrimmedRouteResult | null {
  const totalCoordsM = cumulativeDistancesM.at(-1) ?? 0;
  const hasProfile = Boolean(profile && profile.length >= 2);
  const totalProfileM =
    hasProfile && profile ? profile[profile.length - 1].distance_m : 0;
  const totalRefM =
    hasProfile && totalProfileM > 0 ? totalProfileM : totalCoordsM;

  if (coords.length < 2 || totalCoordsM <= 0 || totalRefM <= 0) return null;

  const sRef = Math.max(0, Math.min(totalRefM, startRefM));
  const eRef = Math.max(sRef, Math.min(totalRefM, endRefM));
  if (eRef - sRef < 20) return null;

  const scale = totalCoordsM / totalRefM;
  const sCoords = sRef * scale;
  const eCoords = eRef * scale;

  const sliced = sliceCoordsAndTimestampsByDistanceM(
    coords,
    cumulativeDistancesM,
    sCoords,
    eCoords,
    trackTimestamps,
  );
  const trimmedCoords = sliced.coords;
  if (trimmedCoords.length < 2) return null;

  const newCum = buildCumulativeDistancesM(trimmedCoords);
  const newDistanceKm = (newCum.at(-1) ?? 0) / 1000;

  let trimmedProfile: ElevationSample[] | null = null;
  if (hasProfile && profile) {
    const startElev = sampleElevationAtDistance(profile, sRef);
    const endElev = sampleElevationAtDistance(profile, eRef);
    const nextProfile: ElevationSample[] = [
      { distance_m: 0, elevation_m: startElev },
    ];
    for (const pt of profile) {
      if (pt.distance_m > sRef + 1e-3 && pt.distance_m < eRef - 1e-3) {
        nextProfile.push({
          distance_m: pt.distance_m - sRef,
          elevation_m: pt.elevation_m,
        });
      }
    }
    nextProfile.push({
      distance_m: eRef - sRef,
      elevation_m: endElev,
    });
    trimmedProfile = nextProfile;
  }

  const newStart = trimmedCoords[0];
  const newEnd = trimmedCoords[trimmedCoords.length - 1];
  let trimmedWaypoints: [number, number][];

  if (isGpxTrack || waypoints.length <= 2) {
    trimmedWaypoints = [newStart, newEnd];
  } else {
    const interior: [number, number][] = [];
    for (let i = 1; i < waypoints.length - 1; i++) {
      const wp = waypoints[i];
      const wpRefDist = findNearestDistanceOnRoute(
        coords,
        cumulativeDistancesM,
        totalRefM,
        wp,
      );
      if (
        wpRefDist !== null &&
        wpRefDist > sRef + 25 &&
        wpRefDist < eRef - 25
      ) {
        interior.push(wp);
      }
    }
    trimmedWaypoints = [newStart, ...interior, newEnd];
  }

  return {
    coords: trimmedCoords,
    waypoints: trimmedWaypoints,
    distanceKm: newDistanceKm,
    elevationProfile: trimmedProfile,
    trackTimestamps: sliced.timestamps,
  };
}
