import { triggerDownload } from "@/shared/api/download";
import type { ElevationSample } from "@/shared/geo/elevation";
import {
  parseGpx,
  sanitizeGpxFilename,
  serializeGpx,
  type ParsedGpx,
} from "@/shared/geo/gpx";
import { demoStore } from "@/features/demo/state/demoStore.svelte";
import { getSavedRoute } from "../api/routesApi";

export async function exportSavedRouteAsGpx(id: string): Promise<void> {
  const detail = demoStore.isDemoActive
    ? (await demoStore.loadRouteById(id))?.route
    : await getSavedRoute(id);
  if (!detail || detail.route_coords.length < 2) return;
  downloadRouteAsGpx(
    detail.name,
    detail.route_coords,
    detail.elevation_profile ?? null,
    detail.track_timestamps ?? null,
  );
}

export async function parseGpxFile(file: File): Promise<ParsedGpx> {
  return parseGpx(await file.text(), file.name);
}

export function downloadRouteAsGpx(
  name: string,
  coords: [number, number][],
  elevationProfile: ElevationSample[] | null,
  trackTimestamps?: (number | null)[] | null,
): void {
  const xml = serializeGpx(name, coords, elevationProfile, trackTimestamps);
  const blob = new Blob([xml], { type: "application/gpx+xml;charset=utf-8" });
  triggerDownload(blob, sanitizeGpxFilename(name));
}

export function reverseElevationProfile(
  profile: ElevationSample[] | null,
): ElevationSample[] | null {
  if (!profile || profile.length < 2) return profile;
  const total = profile[profile.length - 1].distance_m;
  return [...profile].reverse().map((s) => ({
    distance_m: Math.max(0, total - s.distance_m),
    elevation_m: s.elevation_m,
  }));
}

export function buildOutAndBackProfile(
  profile: ElevationSample[] | null,
): ElevationSample[] | null {
  if (!profile || profile.length < 2) return profile;
  const total = profile[profile.length - 1].distance_m;
  const backProfile = profile
    .slice(0, -1)
    .reverse()
    .map((s) => ({
      distance_m: total + (total - s.distance_m),
      elevation_m: s.elevation_m,
    }));
  return [...profile, ...backProfile];
}
