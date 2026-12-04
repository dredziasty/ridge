import { apiFetch, apiJson } from "@/shared/api/apiClient";

export type PlaceKind =
  | "peak"
  | "saddle"
  | "hut"
  | "ridge"
  | "valley"
  | "lake"
  | "locality"
  | "town"
  | "village"
  | "parking"
  | string;

export interface PlaceResult {
  id: string;
  name: string;
  alt_name?: string | null;
  kind: PlaceKind;
  elevation_m: number | null;
  lon: number;
  lat: number;
}

export interface PlaceSearchResponse {
  items: PlaceResult[];
  indexed: boolean;
}

export interface RouteProfilePlace {
  id: string;
  name: string;
  kind: "peak" | "saddle" | "hut" | string;
  elevation_m: number | null;
  lon: number;
  lat: number;
  route_distance_m: number;
  distance_to_route_m: number;
  importance: number;
  priority_rank: number;
}

export interface AlongRoutePlacesResponse {
  items: RouteProfilePlace[];
  indexed: boolean;
}

interface PlaceResultDto {
  id: string;
  name: string;
  alt_name?: string | null;
  kind: string;
  elevation_m?: number | null;
  lon: number;
  lat: number;
}

interface PlaceSearchResponseDto {
  items: PlaceResultDto[];
  indexed: boolean;
}

interface RouteProfilePlaceDto {
  id: string;
  name: string;
  kind: string;
  elevation_m?: number | null;
  lon: number;
  lat: number;
  route_distance_m: number;
  distance_to_route_m: number;
  importance: number;
  priority_rank: number;
}

interface AlongRoutePlacesResponseDto {
  items: RouteProfilePlaceDto[];
  indexed: boolean;
}

function mapPlaceResultFromDto(dto: PlaceResultDto): PlaceResult {
  return {
    id: dto.id,
    name: dto.name,
    alt_name: dto.alt_name ?? null,
    kind: dto.kind,
    elevation_m: dto.elevation_m ?? null,
    lon: dto.lon,
    lat: dto.lat,
  };
}

function mapRouteProfilePlaceFromDto(
  dto: RouteProfilePlaceDto,
): RouteProfilePlace {
  return {
    id: dto.id,
    name: dto.name,
    kind: dto.kind,
    elevation_m: dto.elevation_m ?? null,
    lon: dto.lon,
    lat: dto.lat,
    route_distance_m: dto.route_distance_m,
    distance_to_route_m: dto.distance_to_route_m,
    importance: dto.importance,
    priority_rank: dto.priority_rank,
  };
}

export async function searchPlaces(
  q: string,
  limit = 8,
  signal?: AbortSignal,
): Promise<PlaceSearchResponse> {
  const params = new URLSearchParams({ q, limit: String(limit) });
  const dto = await apiJson<PlaceSearchResponseDto>(
    `/places/search?${params}`,
    { signal },
  );
  return {
    items: dto.items.map(mapPlaceResultFromDto),
    indexed: Boolean(dto.indexed),
  };
}

export async function fetchPlacesAlongRoute(
  coordinates: [number, number][],
  options: { radiusM?: number; limit?: number } = {},
  signal?: AbortSignal,
): Promise<AlongRoutePlacesResponse> {
  const dto = await apiJson<AlongRoutePlacesResponseDto>(
    "/places/along-route",
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        coordinates,
        radius_m: options.radiusM ?? 100,
        limit: options.limit ?? 16,
      }),
      signal,
    },
  );
  return {
    items: dto.items.map(mapRouteProfilePlaceFromDto),
    indexed: Boolean(dto.indexed),
  };
}

export async function listRecentPlaces(
  signal?: AbortSignal,
): Promise<PlaceResult[]> {
  try {
    const dtos = await apiJson<PlaceResultDto[]>("/places/recent", { signal });
    return dtos.map(mapPlaceResultFromDto);
  } catch {
    return [];
  }
}

export async function recordRecentPlace(place: PlaceResult): Promise<void> {
  try {
    await apiFetch("/places/recent", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        id: place.id,
        name: place.name,
        alt_name: place.alt_name ?? null,
        kind: place.kind,
        elevation_m: place.elevation_m,
        lon: place.lon,
        lat: place.lat,
      }),
    });
  } catch {
    // Silent failure: search history sync never blocks map navigation.
  }
}

export async function deleteRecentPlace(placeId: string): Promise<void> {
  try {
    await apiFetch(`/places/recent/${encodeURIComponent(placeId)}`, {
      method: "DELETE",
    });
  } catch {
    // Silent failure.
  }
}

export async function clearRecentPlaces(): Promise<void> {
  try {
    await apiFetch("/places/recent", { method: "DELETE" });
  } catch {
    // Silent failure.
  }
}
