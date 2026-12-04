import { apiJson } from "@/shared/api/apiClient";
import type { BasemapProvider, MapConfig } from "@/shared/geo/mapTypes";

interface BasemapProviderDto {
  id: string;
  name: string;
  group: string;
  kind: string;
  url: string;
  tile_size: number;
  max_zoom: number;
  attribution: string;
  enabled: boolean;
}

interface MapConfigDto {
  basemaps: BasemapProviderDto[];
  dem_url: string;
  hiking_overlay_url: string;
  mtb_overlay_url: string;
}

export function mapBasemapProviderFromDto(
  dto: BasemapProviderDto,
): BasemapProvider {
  return {
    id: dto.id,
    name: dto.name,
    group: dto.group,
    kind: dto.kind === "vector" ? "vector" : "raster",
    url: dto.url,
    tile_size: dto.tile_size,
    max_zoom: dto.max_zoom,
    attribution: dto.attribution,
    enabled: Boolean(dto.enabled),
  };
}

export function mapMapConfigFromDto(dto: MapConfigDto): MapConfig {
  return {
    basemaps: Array.isArray(dto.basemaps)
      ? dto.basemaps.map(mapBasemapProviderFromDto)
      : [],
    dem_url: dto.dem_url,
    hiking_overlay_url: dto.hiking_overlay_url,
    mtb_overlay_url: dto.mtb_overlay_url,
  };
}

export async function fetchMapConfig(signal?: AbortSignal): Promise<MapConfig> {
  const dto = await apiJson<MapConfigDto>("/tiles/providers", { signal });
  return mapMapConfigFromDto(dto);
}
