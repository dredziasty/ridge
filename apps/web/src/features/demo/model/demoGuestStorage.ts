import type { ElevationSample } from "../../../shared/geo/elevation.ts";
import type { StudioConfig } from "../../studio/model/studioTypes.ts";
import {
  GUEST_ROUTE_ID_PREFIX,
  type DemoGuestRoute,
} from "./demoTypes.ts";
import { simplifyPolylineRdp } from "./polylineSimplify.ts";

export const DEMO_GUEST_STORAGE_KEY = "ridge.demo.guestRoutes.v1";
export const DEMO_SHOWCASE_CONFIGS_KEY = "ridge.demo.showcaseConfigs.v1";
const MAX_GUEST_ROUTES = 12;
const MAX_STORED_COORDS = 2500;
const MAX_STORED_PROFILE = 800;

export interface StorageLike {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}

interface StoredGuestPayloadV1 {
  version: 1;
  routes: DemoGuestRoute[];
}

function getBrowserStorage(): StorageLike | null {
  try {
    if (typeof window !== "undefined" && window.localStorage) {
      return window.localStorage;
    }
  } catch {
    // Private browsing or blocked storage.
  }
  return null;
}

export function createGuestRouteId(): string {
  if (typeof crypto !== "undefined" && typeof crypto.randomUUID === "function") {
    return `${GUEST_ROUTE_ID_PREFIX}${crypto.randomUUID()}`;
  }
  return `${GUEST_ROUTE_ID_PREFIX}${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

export function buildGuestThumbnailPath(
  coords: [number, number][],
): string | null {
  const valid = coords.filter(
    ([lon, lat]) => Number.isFinite(lon) && Number.isFinite(lat),
  );
  if (valid.length < 2) return null;

  const viewbox = 44;
  const padding = 5;
  let minLon = Number.POSITIVE_INFINITY;
  let maxLon = Number.NEGATIVE_INFINITY;
  let minLat = Number.POSITIVE_INFINITY;
  let maxLat = Number.NEGATIVE_INFINITY;
  for (const [lon, lat] of valid) {
    if (lon < minLon) minLon = lon;
    if (lon > maxLon) maxLon = lon;
    if (lat < minLat) minLat = lat;
    if (lat > maxLat) maxLat = lat;
  }

  const midLat = 0.5 * (minLat + maxLat);
  const cosLat = Math.max(Math.abs(Math.cos((midLat * Math.PI) / 180)), 1e-4);
  const spanX = (maxLon - minLon) * cosLat;
  const spanY = maxLat - minLat;
  const span = Math.max(spanX, spanY);
  if (span < 1e-9) return "M22 22L22 22";

  const drawable = viewbox - 2 * padding;
  const geoSpan = Math.max(maxLon - minLon, maxLat - minLat);
  let simplified = simplifyPolylineRdp(valid, (geoSpan / drawable) * 0.65);
  if (simplified.length > 36) {
    const step = (simplified.length - 1) / 35;
    simplified = Array.from(
      { length: 36 },
      (_, i) => simplified[Math.min(simplified.length - 1, Math.round(i * step))],
    );
  }

  const scale = drawable / span;
  const offsetX = padding + (drawable - spanX * scale) * 0.5;
  const offsetY = padding + (drawable - spanY * scale) * 0.5;

  const parts: string[] = [];
  for (const [lon, lat] of simplified) {
    const px = Math.round((offsetX + (lon - minLon) * cosLat * scale) * 10) / 10;
    const py =
      Math.round((viewbox - (offsetY + (lat - minLat) * scale)) * 10) / 10;
    parts.push(`${parts.length === 0 ? "M" : "L"}${px} ${py}`);
  }
  return parts.join("");
}

function downsampleProfile(
  profile: ElevationSample[] | null,
  maxSamples: number,
): ElevationSample[] | null {
  if (!profile || profile.length <= maxSamples) return profile;
  const step = (profile.length - 1) / (maxSamples - 1);
  return Array.from({ length: maxSamples }, (_, i) => {
    const idx = i === maxSamples - 1 ? profile.length - 1 : Math.round(i * step);
    const s = profile[idx];
    return {
      distance_m: Math.round(s.distance_m * 10) / 10,
      elevation_m: Math.round(s.elevation_m * 10) / 10,
    };
  });
}

function sanitizeGuestRoute(raw: unknown): DemoGuestRoute | null {
  if (!raw || typeof raw !== "object") return null;
  const obj = raw as Record<string, unknown>;
  if (
    typeof obj.id !== "string" ||
    !obj.id.startsWith(GUEST_ROUTE_ID_PREFIX) ||
    typeof obj.name !== "string"
  ) {
    return null;
  }

  const coords = Array.isArray(obj.route_coords)
    ? obj.route_coords
        .filter(
          (p): p is [number, number] =>
            Array.isArray(p) &&
            p.length >= 2 &&
            typeof p[0] === "number" &&
            typeof p[1] === "number" &&
            Number.isFinite(p[0]) &&
            Number.isFinite(p[1]),
        )
        .slice(0, MAX_STORED_COORDS)
    : [];
  if (coords.length < 2) return null;

  const waypoints = Array.isArray(obj.waypoints)
    ? obj.waypoints.filter(
        (p): p is [number, number] =>
          Array.isArray(p) &&
          p.length >= 2 &&
          typeof p[0] === "number" &&
          typeof p[1] === "number" &&
          Number.isFinite(p[0]) &&
          Number.isFinite(p[1]),
      )
    : [coords[0], coords[coords.length - 1]];

  const profile = Array.isArray(obj.elevation_profile)
    ? obj.elevation_profile
        .filter(
          (s): s is ElevationSample =>
            Boolean(s) &&
            typeof s === "object" &&
            typeof (s as ElevationSample).distance_m === "number" &&
            typeof (s as ElevationSample).elevation_m === "number",
        )
        .slice(0, MAX_STORED_PROFILE)
    : null;

  const distanceKm =
    typeof obj.distance_km === "number" && Number.isFinite(obj.distance_km)
      ? obj.distance_km
      : 0;
  const ascentM =
    typeof obj.ascent_m === "number" && Number.isFinite(obj.ascent_m)
      ? obj.ascent_m
      : null;

  return {
    id: obj.id,
    name: obj.name.trim() || "Trasa demo",
    distance_km: distanceKm,
    ascent_m: ascentM,
    waypoints: waypoints.length >= 2 ? waypoints : [coords[0], coords[coords.length - 1]],
    route_coords: coords,
    elevation_profile: profile && profile.length >= 2 ? profile : null,
    source: obj.source === "gpx" ? "gpx" : "routed",
    track_timestamps: null,
    studio_config:
      obj.studio_config && typeof obj.studio_config === "object"
        ? (obj.studio_config as StudioConfig)
        : null,
    thumbnail_path:
      typeof obj.thumbnail_path === "string"
        ? obj.thumbnail_path
        : buildGuestThumbnailPath(coords),
    created_at:
      typeof obj.created_at === "string"
        ? obj.created_at
        : new Date().toISOString(),
  };
}

export function loadGuestRoutesFromStorage(
  storage: StorageLike | null = getBrowserStorage(),
): DemoGuestRoute[] {
  if (!storage) return [];
  try {
    const raw = storage.getItem(DEMO_GUEST_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw) as Partial<StoredGuestPayloadV1>;
    if (!parsed || !Array.isArray(parsed.routes)) return [];
    const routes: DemoGuestRoute[] = [];
    for (const item of parsed.routes) {
      const clean = sanitizeGuestRoute(item);
      if (clean) routes.push(clean);
      if (routes.length >= MAX_GUEST_ROUTES) break;
    }
    return routes;
  } catch {
    return [];
  }
}

function compactRouteForStorage(route: DemoGuestRoute): DemoGuestRoute {
  const coords =
    route.route_coords.length > MAX_STORED_COORDS
      ? simplifyPolylineRdp(route.route_coords, 0.00005).slice(0, MAX_STORED_COORDS)
      : route.route_coords;
  return {
    ...route,
    route_coords: coords,
    elevation_profile: downsampleProfile(route.elevation_profile, MAX_STORED_PROFILE),
    // Strip large timestamp arrays from localStorage to stay well inside quota.
    track_timestamps: null,
  };
}

export function saveGuestRoutesToStorage(
  routes: DemoGuestRoute[],
  storage: StorageLike | null = getBrowserStorage(),
): boolean {
  if (!storage) return false;
  const trimmed = routes.slice(0, MAX_GUEST_ROUTES).map(compactRouteForStorage);

  // Attempt write; if localStorage quota is exceeded, progressively drop oldest entries.
  for (let count = trimmed.length; count >= 0; count--) {
    try {
      const payload: StoredGuestPayloadV1 = {
        version: 1,
        routes: trimmed.slice(0, count),
      };
      storage.setItem(DEMO_GUEST_STORAGE_KEY, JSON.stringify(payload));
      return count === trimmed.length;
    } catch {
      // Retry with fewer entries.
    }
  }
  return false;
}

export function loadShowcaseStudioConfigs(
  storage: StorageLike | null = getBrowserStorage(),
): Record<string, StudioConfig> {
  if (!storage) return {};
  try {
    const raw = storage.getItem(DEMO_SHOWCASE_CONFIGS_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return {};
    }
    return parsed as Record<string, StudioConfig>;
  } catch {
    return {};
  }
}

export function saveShowcaseStudioConfigs(
  configs: Record<string, StudioConfig>,
  storage: StorageLike | null = getBrowserStorage(),
): boolean {
  if (!storage) return false;
  try {
    storage.setItem(DEMO_SHOWCASE_CONFIGS_KEY, JSON.stringify(configs));
    return true;
  } catch {
    return false;
  }
}
