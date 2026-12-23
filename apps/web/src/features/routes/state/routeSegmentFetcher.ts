import type { ElevationSample } from "@/shared/geo/elevation";
import { demoStore } from "@/features/demo/state/demoStore.svelte";
import { fetchRouteSegment, type RouteSegment } from "../api/routingApi";

export interface CombinedRouteResult {
  coords: [number, number][];
  distanceKm: number;
  profile: ElevationSample[] | null;
}

export class RouteSegmentCache {
  private cache = new Map<string, RouteSegment>();

  private key(a: [number, number], b: [number, number]): string {
    return `${a[0].toFixed(6)},${a[1].toFixed(6)}->${b[0].toFixed(6)},${b[1].toFixed(6)}`;
  }

  async getSegment(
    a: [number, number],
    b: [number, number],
    signal: AbortSignal,
  ): Promise<RouteSegment> {
    const k = this.key(a, b);
    const cached = this.cache.get(k);
    if (cached) return cached;

    const segment = demoStore.isDemoActive
      ? await demoStore.fetchDemoSegment(a, b, signal)
      : await fetchRouteSegment(a, b, signal);
    if (this.cache.size >= 128) {
      const oldest = this.cache.keys().next().value;
      if (oldest !== undefined) this.cache.delete(oldest);
    }
    this.cache.set(k, segment);
    return segment;
  }
}

export async function fetchCombinedRoute(
  waypoints: [number, number][],
  cache: RouteSegmentCache,
  signal: AbortSignal,
): Promise<CombinedRouteResult | null> {
  const coords: [number, number][] = [];
  let distanceKm = 0;
  let profile: ElevationSample[] | null = [];

  const segmentPromises: Promise<RouteSegment>[] = [];
  for (let i = 0; i < waypoints.length - 1; i++) {
    segmentPromises.push(
      cache.getSegment(waypoints[i], waypoints[i + 1], signal),
    );
  }
  const segments = await Promise.all(segmentPromises);
  if (signal.aborted) return null;

  for (const segment of segments) {
    const firstCoord = coords.length > 0 ? 1 : 0;
    for (let j = firstCoord; j < segment.coordinates.length; j++) {
      coords.push(segment.coordinates[j]);
    }
    distanceKm += segment.distanceKm;

    if (profile !== null) {
      if (segment.elevationProfile === null) {
        profile = null;
      } else {
        const offset = profile.at(-1)?.distance_m ?? 0;
        const firstSample = profile.length > 0 ? 1 : 0;
        for (const sample of segment.elevationProfile.slice(firstSample)) {
          profile.push({
            distance_m: offset + sample.distance_m,
            elevation_m: sample.elevation_m,
          });
        }
      }
    }
  }

  return {
    coords,
    distanceKm,
    profile: profile?.length ? profile : null,
  };
}
