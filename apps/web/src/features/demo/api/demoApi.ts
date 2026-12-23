import { ApiError, apiFetch, apiJson } from "@/shared/api/apiClient";
import type { RouteSegment } from "@/features/routes/api/routingApi";
import { decodeDemBuffer } from "@/features/studio/api/demDecoder";
import type {
  DemCropQuery,
  RouteDemData,
  RoutePlacesResponse,
} from "@/features/studio/model/studioTypes";
import type { DemoConfig, DemoSessionInfo } from "../model/demoTypes";

interface DemoBoundsDto {
  max_routing_distance_km: number;
  max_terrain_span_km: number;
  max_terrain_points: number;
  max_terrain_grid: number;
  max_terrain_body_bytes: number;
}

interface DemoConfigDto {
  enabled: boolean;
  turnstile_site_key?: string | null;
  session_ttl_secs: number;
  bounds: DemoBoundsDto;
}

interface DemoSessionResponseDto {
  expires_at: number;
  expires_in_secs: number;
}

interface DemoRoutingResponseDto {
  coordinates?: [number, number][];
  geometry?: { coordinates?: [number, number][] };
  distance_km?: number;
  elevation_profile?: { distance_m: number; elevation_m: number }[] | null;
}

interface DemoRoutePlaceDto {
  id: string;
  name: string;
  kind: string;
  elevation_m?: number | null;
  lon: number;
  lat: number;
  x_m: number;
  y_m: number;
  distance_to_route_m: number;
  on_route: boolean;
  importance: number;
}

interface DemoTerrainResponseDto {
  dem_base64: string;
  dem_source: string;
  places: {
    items: DemoRoutePlaceDto[];
    indexed: boolean;
  };
}

export const DISABLED_DEMO_CONFIG: DemoConfig = {
  enabled: false,
  turnstileSiteKey: null,
  sessionTtlSecs: 3600,
  bounds: {
    maxRoutingDistanceKm: 35,
    maxTerrainSpanKm: 40,
    maxTerrainPoints: 2000,
    maxTerrainGrid: 220,
    maxTerrainBodyBytes: 256 * 1024,
  },
};

function mapDemoConfigFromDto(dto: DemoConfigDto): DemoConfig {
  return {
    enabled: Boolean(dto.enabled),
    turnstileSiteKey: dto.turnstile_site_key ?? null,
    sessionTtlSecs: dto.session_ttl_secs ?? 3600,
    bounds: {
      maxRoutingDistanceKm: dto.bounds?.max_routing_distance_km ?? 35,
      maxTerrainSpanKm: dto.bounds?.max_terrain_span_km ?? 40,
      maxTerrainPoints: dto.bounds?.max_terrain_points ?? 2000,
      maxTerrainGrid: dto.bounds?.max_terrain_grid ?? 220,
      maxTerrainBodyBytes: dto.bounds?.max_terrain_body_bytes ?? 256 * 1024,
    },
  };
}

function decodeBase64ToArrayBuffer(b64: string): ArrayBuffer {
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

function mapPlacesFromDto(
  dto: DemoTerrainResponseDto["places"],
): RoutePlacesResponse {
  return {
    items: (dto?.items ?? []).map((item) => ({
      id: item.id,
      name: item.name,
      kind: item.kind,
      elevation_m: item.elevation_m ?? null,
      lon: item.lon,
      lat: item.lat,
      x_m: item.x_m,
      y_m: item.y_m,
      distance_to_route_m: item.distance_to_route_m,
      on_route: Boolean(item.on_route),
      importance: item.importance,
    })),
    indexed: Boolean(dto?.indexed),
  };
}

export async function fetchDemoConfig(
  signal?: AbortSignal,
): Promise<DemoConfig> {
  try {
    const res = await apiFetch("/demo/config", { method: "GET", signal });
    if (res.status === 404 || res.status === 405) {
      return DISABLED_DEMO_CONFIG;
    }
    if (!res.ok) {
      return DISABLED_DEMO_CONFIG;
    }
    const dto = (await res.json()) as DemoConfigDto;
    return mapDemoConfigFromDto(dto);
  } catch {
    return DISABLED_DEMO_CONFIG;
  }
}

export async function createDemoSession(
  turnstileToken: string,
  signal?: AbortSignal,
): Promise<DemoSessionInfo> {
  const dto = await apiJson<DemoSessionResponseDto>("/demo/session", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ turnstile_token: turnstileToken }),
    signal,
  });
  return {
    expiresAt: dto.expires_at,
    expiresInSecs: dto.expires_in_secs,
  };
}

export async function fetchDemoRouteSegment(
  from: [number, number],
  to: [number, number],
  signal?: AbortSignal,
): Promise<RouteSegment> {
  const params = new URLSearchParams({
    lon1: String(from[0]),
    lat1: String(from[1]),
    lon2: String(to[0]),
    lat2: String(to[1]),
  });
  const dto = await apiJson<DemoRoutingResponseDto>(`/demo/routing?${params}`, {
    method: "GET",
    signal,
  });
  return {
    coordinates: dto.coordinates ?? dto.geometry?.coordinates ?? [],
    distanceKm: dto.distance_km ?? 0,
    elevationProfile: dto.elevation_profile ?? null,
  };
}

export async function fetchDemoTerrain(
  coordinates: [number, number][],
  crop: DemCropQuery,
  maxGrid = 220,
  placesLimit = 15,
  signal?: AbortSignal,
): Promise<{ dem: RouteDemData; places: RoutePlacesResponse }> {
  const dto = await apiJson<DemoTerrainResponseDto>("/demo/terrain", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      coordinates,
      margin_pct: crop.marginPct,
      rotation_deg: crop.rotationDeg,
      offset_x_pct: crop.offsetXPct,
      offset_y_pct: crop.offsetYPct,
      square_crop: crop.squareCrop,
      max_grid: maxGrid,
      places_limit: placesLimit,
    }),
    signal,
  });

  const buffer = decodeBase64ToArrayBuffer(dto.dem_base64);
  const dem = decodeDemBuffer(buffer, dto.dem_source ?? "terrarium");
  const places = mapPlacesFromDto(dto.places);
  return { dem, places };
}

export function isDemoSessionError(err: unknown): boolean {
  if (!(err instanceof ApiError) || err.status !== 401) return false;
  return (
    err.code === "demo_session_required" ||
    err.code === "demo_session_invalid" ||
    err.code === "demo_session_expired" ||
    err.code === null
  );
}
