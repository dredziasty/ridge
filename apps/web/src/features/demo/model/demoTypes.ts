import type { ElevationSample } from "@/shared/geo/elevation";
import type { RouteProfilePlace } from "@/features/map/api/placesApi";
import type { RouteSummary, SavedRoute } from "@/features/routes/model/routeTypes";
import type {
  DemCropQuery,
  DemSourceUsed,
  StudioConfig,
} from "@/features/studio/model/studioTypes";

export const SHOWCASE_ROUTE_ID_PREFIX = "demo-showcase-";
export const GUEST_ROUTE_ID_PREFIX = "demo-guest-";
export const DEMO_STUDIO_ALIAS_ID = "demo";

export interface DemoBounds {
  maxRoutingDistanceKm: number;
  maxTerrainSpanKm: number;
  maxTerrainPoints: number;
  maxTerrainGrid: number;
  maxTerrainBodyBytes: number;
}

export interface DemoConfig {
  enabled: boolean;
  turnstileSiteKey: string | null;
  sessionTtlSecs: number;
  bounds: DemoBounds;
}

export interface DemoSessionInfo {
  expiresAt: number;
  expiresInSecs: number;
}

export interface ShowcaseRouteManifestItem {
  id: string;
  slug: string;
  name: string;
  region: string;
  description: string;
  distance_km: number;
  ascent_m: number | null;
  tags: string[];
  thumbnail_path: string | null;
}

export interface ShowcaseManifest {
  version: number;
  default_slug: string;
  routes: ShowcaseRouteManifestItem[];
}

export interface ShowcaseRouteDetail extends ShowcaseRouteManifestItem {
  waypoints: [number, number][];
  route_coords: [number, number][];
  elevation_profile: ElevationSample[] | null;
  profile_places: RouteProfilePlace[];
  dem_crop: DemCropQuery;
  dem_source: DemSourceUsed;
  default_studio_config: StudioConfig | null;
}

export interface DemoGuestRoute {
  id: string;
  name: string;
  distance_km: number;
  ascent_m: number | null;
  waypoints: [number, number][];
  route_coords: [number, number][];
  elevation_profile: ElevationSample[] | null;
  source: "gpx" | "routed";
  track_timestamps: (number | null)[] | null;
  studio_config: StudioConfig | null;
  thumbnail_path: string | null;
  created_at: string;
}

export type TurnstileGateReason = "routing" | "terrain";

export function isShowcaseRouteId(id: string | null | undefined): boolean {
  return typeof id === "string" && id.startsWith(SHOWCASE_ROUTE_ID_PREFIX);
}

export function isGuestRouteId(id: string | null | undefined): boolean {
  return typeof id === "string" && id.startsWith(GUEST_ROUTE_ID_PREFIX);
}

export function showcaseSlugFromId(id: string): string | null {
  if (!isShowcaseRouteId(id)) return null;
  const slug = id.slice(SHOWCASE_ROUTE_ID_PREFIX.length);
  return slug.length > 0 ? slug : null;
}

export function showcaseItemToRouteSummary(
  item: ShowcaseRouteManifestItem,
): RouteSummary {
  return {
    id: item.id,
    name: item.name,
    distance_km: item.distance_km,
    created_at: "2026-01-01T00:00:00Z",
    ascent_m: item.ascent_m,
    tags: item.tags,
    planned_for_print: false,
    exclude_from_stats: false,
    print_count: 0,
    thumbnail_path: item.thumbnail_path,
    trip_date: null,
    access_role: "viewer",
    owner_username: "ridge",
    owner_display_name: item.region,
    shared_with_count: 0,
  };
}

export function showcaseDetailToSavedRoute(
  detail: ShowcaseRouteDetail,
  studioConfigOverride?: StudioConfig | null,
): SavedRoute {
  return {
    ...showcaseItemToRouteSummary(detail),
    waypoints: detail.waypoints,
    route_coords: detail.route_coords,
    elevation_profile: detail.elevation_profile,
    studio_config: studioConfigOverride ?? detail.default_studio_config,
    source: "routed",
    track_timestamps: null,
  };
}

export function guestRouteToSummary(route: DemoGuestRoute): RouteSummary {
  return {
    id: route.id,
    name: route.name,
    distance_km: route.distance_km,
    created_at: route.created_at,
    ascent_m: route.ascent_m,
    tags: route.source === "gpx" ? ["GPX"] : ["Własna"],
    planned_for_print: false,
    exclude_from_stats: false,
    print_count: 0,
    thumbnail_path: route.thumbnail_path,
    trip_date: null,
    access_role: "owner",
    owner_username: "demo",
    owner_display_name: "Lokalna",
    shared_with_count: 0,
  };
}

export function guestRouteToSavedRoute(route: DemoGuestRoute): SavedRoute {
  return {
    ...guestRouteToSummary(route),
    waypoints: route.waypoints,
    route_coords: route.route_coords,
    elevation_profile: route.elevation_profile,
    studio_config: route.studio_config,
    source: route.source,
    track_timestamps: route.track_timestamps,
  };
}
