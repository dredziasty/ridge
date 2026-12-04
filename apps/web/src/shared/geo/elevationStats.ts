import { sampleCoordAtDistance } from "./distance";

export interface ElevationSample {
  distance_m: number;
  elevation_m: number;
}

export interface ElevationStats {
  ascentM: number;
  descentM: number;
  minElevM: number;
  maxElevM: number;
  distanceM: number;
  estimatedMinutes: number;
  gotPoints: number;
}

export interface RouteHoverPoint {
  coord: [number, number];
  distanceM: number;
  elevationM: number;
  gradePct: number;
}

export interface SegmentStats {
  distanceM: number;
  ascentM: number;
  descentM: number;
  estimatedMinutes: number;
  gotPoints: number;
}

export function computeElevationStats(
  profile: ElevationSample[] | null,
): ElevationStats | null {
  if (!profile || profile.length === 0) return null;

  let ascentM = 0;
  let descentM = 0;
  let minElevM = profile[0].elevation_m;
  let maxElevM = profile[0].elevation_m;

  for (let i = 1; i < profile.length; i++) {
    const prev = profile[i - 1].elevation_m;
    const curr = profile[i].elevation_m;
    const delta = curr - prev;
    if (delta > 0) {
      ascentM += delta;
    } else {
      descentM += -delta;
    }
    if (curr < minElevM) minElevM = curr;
    if (curr > maxElevM) maxElevM = curr;
  }

  const distanceM = Math.max(0, profile[profile.length - 1].distance_m);
  const distanceKm = distanceM / 1000;

  // Naismith-style mountain hiking time estimate:
  // ~4.2 km/h flat pace + 600 m/h climbing + slight steep-descent overhead
  const hours = distanceKm / 4.2 + ascentM / 600 + descentM / 2400;
  const estimatedMinutes = Math.max(1, Math.round(hours * 60));

  // Polish PTTK GOT points: 1 pt per km + 1 pt per 100 m elevation gain
  const gotPoints = Math.max(1, Math.round(distanceKm + ascentM / 100));

  return {
    ascentM,
    descentM,
    minElevM,
    maxElevM,
    distanceM,
    estimatedMinutes,
    gotPoints,
  };
}

export function formatDuration(minutes: number): string {
  const rounded = Math.max(1, Math.round(minutes));
  const h = Math.floor(rounded / 60);
  const m = rounded % 60;
  if (h === 0) return `${m} min`;
  if (m === 0) return `${h} h`;
  return `${h} h ${m} min`;
}

export function sampleElevationAtDistance(
  profile: ElevationSample[],
  targetDistanceM: number,
): number {
  const n = profile.length;
  if (n === 0) return 0;
  if (n === 1 || targetDistanceM <= profile[0].distance_m) {
    return profile[0].elevation_m;
  }
  if (targetDistanceM >= profile[n - 1].distance_m) {
    return profile[n - 1].elevation_m;
  }

  let lo = 0;
  let hi = n - 1;
  while (lo + 1 < hi) {
    const mid = (lo + hi) >> 1;
    if (profile[mid].distance_m <= targetDistanceM) {
      lo = mid;
    } else {
      hi = mid;
    }
  }

  const a = profile[lo];
  const b = profile[hi];
  const span = b.distance_m - a.distance_m;
  if (span <= 1e-6) return a.elevation_m;
  const t = (targetDistanceM - a.distance_m) / span;
  return a.elevation_m + (b.elevation_m - a.elevation_m) * t;
}

export function sampleRoutePointAtDistance(
  coords: [number, number][],
  cumulativeDistancesM: number[],
  profile: ElevationSample[],
  targetDistanceM: number,
): RouteHoverPoint | null {
  if (coords.length < 2 || profile.length < 2) return null;

  const totalProfileM = profile[profile.length - 1].distance_m;
  const totalCoordsM = cumulativeDistancesM[cumulativeDistancesM.length - 1] ?? 0;
  if (totalProfileM <= 0 || totalCoordsM <= 0) return null;

  const clampedM = Math.max(0, Math.min(totalProfileM, targetDistanceM));
  const elevationM = sampleElevationAtDistance(profile, clampedM);

  // Smooth grade over ~100 m window to avoid DEM quantization noise
  const halfWindow = Math.min(60, Math.max(20, totalProfileM * 0.01));
  const dBefore = Math.max(0, clampedM - halfWindow);
  const dAfter = Math.min(totalProfileM, clampedM + halfWindow);
  const dSpan = dAfter - dBefore;
  const gradePct =
    dSpan > 1
      ? ((sampleElevationAtDistance(profile, dAfter) -
          sampleElevationAtDistance(profile, dBefore)) /
          dSpan) *
        100
      : 0;

  const mappedCoordsDist = (clampedM / totalProfileM) * totalCoordsM;
  const coord = sampleCoordAtDistance(
    coords,
    cumulativeDistancesM,
    mappedCoordsDist,
  );
  if (!coord) return null;

  return {
    coord,
    distanceM: clampedM,
    elevationM,
    gradePct,
  };
}

export function computeSegmentStats(
  profile: ElevationSample[] | null,
  startDistM: number,
  endDistM: number,
): SegmentStats | null {
  if (!profile || profile.length < 2) return null;
  const totalM = profile[profile.length - 1].distance_m;
  const s = Math.max(0, Math.min(totalM, startDistM));
  const e = Math.max(s, Math.min(totalM, endDistM));
  const distanceM = e - s;
  if (distanceM <= 0) {
    return {
      distanceM: 0,
      ascentM: 0,
      descentM: 0,
      estimatedMinutes: 0,
      gotPoints: 0,
    };
  }

  const sliced: ElevationSample[] = [
    { distance_m: 0, elevation_m: sampleElevationAtDistance(profile, s) },
  ];
  for (const pt of profile) {
    if (pt.distance_m > s && pt.distance_m < e) {
      sliced.push({ distance_m: pt.distance_m - s, elevation_m: pt.elevation_m });
    }
  }
  sliced.push({
    distance_m: distanceM,
    elevation_m: sampleElevationAtDistance(profile, e),
  });

  const stats = computeElevationStats(sliced);
  if (!stats) return null;

  return {
    distanceM,
    ascentM: stats.ascentM,
    descentM: stats.descentM,
    estimatedMinutes: stats.estimatedMinutes,
    gotPoints: stats.gotPoints,
  };
}
