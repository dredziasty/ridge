import {
  computeSegmentStats,
  sampleElevationAtDistance,
  type ElevationSample,
} from "./elevationStats";

export interface RouteLegStop {
  id: string;
  name: string;
  kind: "start" | "end" | "peak" | "saddle" | "hut" | string;
  elevationM: number | null;
  profileDistanceM: number;
  lon?: number;
  lat?: number;
  legDistanceM: number;
  legAscentM: number;
  legDescentM: number;
  legMinutes: number;
  legGotPoints: number;
  cumulativeMinutes: number;
}

export function buildRouteLegs(
  profile: ElevationSample[] | null,
  pois: ReadonlyArray<{
    id: string;
    name: string;
    kind: string;
    elevation_m: number | null;
    route_distance_m: number;
    lon: number;
    lat: number;
  }>,
  totalCoordsM: number,
): RouteLegStop[] {
  if (!profile || profile.length < 2) return [];
  const totalProfileM = profile[profile.length - 1].distance_m;
  if (totalProfileM <= 0) return [];

  const scale = totalCoordsM > 0 ? totalProfileM / totalCoordsM : 1;

  const stops: Array<{
    id: string;
    name: string;
    kind: string;
    elevationM: number | null;
    profileDistanceM: number;
    lon?: number;
    lat?: number;
  }> = [
    {
      id: "__start",
      name: "Start",
      kind: "start",
      elevationM: Math.round(profile[0].elevation_m),
      profileDistanceM: 0,
    },
  ];

  for (const poi of pois) {
    const mappedM = Math.max(
      0,
      Math.min(totalProfileM, poi.route_distance_m * scale),
    );
    // Avoid collapsing with Start or Meta if literally within 30 m
    if (mappedM < 30 || totalProfileM - mappedM < 30) continue;
    stops.push({
      id: poi.id,
      name: poi.name,
      kind: poi.kind,
      elevationM:
        poi.elevation_m ??
        Math.round(sampleElevationAtDistance(profile, mappedM)),
      profileDistanceM: mappedM,
      lon: poi.lon,
      lat: poi.lat,
    });
  }

  stops.sort((a, b) => a.profileDistanceM - b.profileDistanceM);

  stops.push({
    id: "__end",
    name: "Meta",
    kind: "end",
    elevationM: Math.round(profile[profile.length - 1].elevation_m),
    profileDistanceM: totalProfileM,
  });

  const legs: RouteLegStop[] = [];
  let cumulativeMinutes = 0;

  for (let i = 0; i < stops.length; i++) {
    const cur = stops[i];
    if (i === 0) {
      legs.push({
        ...cur,
        legDistanceM: 0,
        legAscentM: 0,
        legDescentM: 0,
        legMinutes: 0,
        legGotPoints: 0,
        cumulativeMinutes: 0,
      });
      continue;
    }

    const prev = stops[i - 1];
    const seg = computeSegmentStats(
      profile,
      prev.profileDistanceM,
      cur.profileDistanceM,
    );
    const legMinutes = seg?.estimatedMinutes ?? 0;
    cumulativeMinutes += legMinutes;

    legs.push({
      ...cur,
      legDistanceM: seg?.distanceM ?? 0,
      legAscentM: seg?.ascentM ?? 0,
      legDescentM: seg?.descentM ?? 0,
      legMinutes,
      legGotPoints: seg?.gotPoints ?? 0,
      cumulativeMinutes,
    });
  }

  return legs;
}
