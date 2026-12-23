import {
  computeElevationStats,
  findNearestDistanceOnRoute,
  sampleRoutePointAtDistance,
  type ElevationSample,
  type RouteHoverPoint,
} from "@/shared/geo/elevation";
import {
  fetchPlacesAlongRoute,
  type RouteProfilePlace,
} from "@/features/map/api/placesApi";
import { demoStore } from "@/features/demo/state/demoStore.svelte";

export class RouteProfileState {
  elevationProfile = $state<ElevationSample[] | null>(null);
  ascentM = $state<number | null>(null);
  descentM = $state<number | null>(null);
  minElevationM = $state<number | null>(null);
  maxElevationM = $state<number | null>(null);
  estimatedMinutes = $state<number | null>(null);
  gotPoints = $state<number | null>(null);
  hoverDistanceM = $state<number | null>(null);
  trimRangeM = $state<[number, number] | null>(null);
  routeProfilePlaces = $state<RouteProfilePlace[]>([]);
  hoveredPoiId = $state<string | null>(null);

  setElevationFromProfile(
    profile: ElevationSample[] | null,
    fallbackAscentM: number | null = null,
  ) {
    this.elevationProfile = profile;
    this.hoverDistanceM = null;

    const stats = computeElevationStats(profile);
    if (!stats) {
      this.ascentM = fallbackAscentM;
      this.descentM = null;
      this.minElevationM = null;
      this.maxElevationM = null;
      this.estimatedMinutes = null;
      this.gotPoints = null;
      return;
    }

    this.ascentM = stats.ascentM;
    this.descentM = stats.descentM;
    this.minElevationM = stats.minElevM;
    this.maxElevationM = stats.maxElevM;
    this.estimatedMinutes = stats.estimatedMinutes;
    this.gotPoints = stats.gotPoints;
  }

  computeHoverPoint(
    routeCoords: [number, number][],
    cumulativeDistancesM: number[],
  ): RouteHoverPoint | null {
    if (this.hoverDistanceM === null || !this.elevationProfile) return null;
    return sampleRoutePointAtDistance(
      routeCoords,
      cumulativeDistancesM,
      this.elevationProfile,
      this.hoverDistanceM,
    );
  }

  computeTotalReferenceDistanceM(cumulativeDistancesM: number[]): number {
    if (this.elevationProfile && this.elevationProfile.length >= 2) {
      const last =
        this.elevationProfile[this.elevationProfile.length - 1].distance_m;
      if (last > 0) return last;
    }
    return cumulativeDistancesM.at(-1) ?? 0;
  }

  setHoverFromLngLat(
    routeCoords: [number, number][],
    cumulativeDistancesM: number[],
    lngLat: [number, number] | null,
  ) {
    if (
      !lngLat ||
      !this.elevationProfile ||
      this.elevationProfile.length < 2 ||
      routeCoords.length < 2
    ) {
      this.hoverDistanceM = null;
      return;
    }
    const totalProfileM =
      this.elevationProfile[this.elevationProfile.length - 1].distance_m;
    this.hoverDistanceM = findNearestDistanceOnRoute(
      routeCoords,
      cumulativeDistancesM,
      totalProfileM,
      lngLat,
    );
  }

  setTrimRange(totalM: number, startM: number, endM: number) {
    if (totalM <= 0) return;
    const minSpan = Math.min(25, totalM * 0.05);
    const s = Math.max(0, Math.min(totalM - minSpan, startM));
    const e = Math.max(s + minSpan, Math.min(totalM, endM));
    this.trimRangeM = [s, e];
  }

  async loadRouteProfilePlaces(
    coords: [number, number][],
    signal?: AbortSignal,
  ): Promise<void> {
    if (demoStore.isDemoActive) return;
    try {
      const resp = await fetchPlacesAlongRoute(
        coords,
        { radiusM: 110, limit: 16 },
        signal,
      );
      if (!signal?.aborted) {
        this.routeProfilePlaces = resp.items;
      }
    } catch {
      // Ignore aborts / network blips; profile remains usable without POIs
    }
  }

  reset() {
    this.setElevationFromProfile(null);
    this.trimRangeM = null;
    this.routeProfilePlaces = [];
    this.hoveredPoiId = null;
  }
}
