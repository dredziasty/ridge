import { apiJson } from "@/shared/api/apiClient";
import type { ElevationSample } from "@/shared/geo/elevation";

export interface RouteSegment {
  coordinates: [number, number][];
  distanceKm: number;
  elevationProfile: ElevationSample[] | null;
}

interface RouteSegmentDto {
  coordinates?: [number, number][];
  geometry?: { coordinates?: [number, number][] };
  distance_km?: number;
  elevation_profile?: ElevationSample[] | null;
}

function mapRouteSegmentFromDto(dto: RouteSegmentDto): RouteSegment {
  return {
    coordinates: dto.coordinates ?? dto.geometry?.coordinates ?? [],
    distanceKm: dto.distance_km ?? 0,
    elevationProfile: dto.elevation_profile ?? null,
  };
}

export async function fetchRouteSegment(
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

  const dto = await apiJson<RouteSegmentDto>(`/route?${params}`, {
    method: "POST",
    signal,
  });
  return mapRouteSegmentFromDto(dto);
}
