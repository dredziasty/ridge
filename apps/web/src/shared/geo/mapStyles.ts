import type { StyleSpecification } from "maplibre-gl";
import type { BasemapProvider, MapConfig } from "./mapTypes";

export const MAX_ZOOM_LIMIT = 22;
export const DEFAULT_PROVIDER_MAX_ZOOM = 18;
export const MAX_CAMERA_OVERZOOM_CAP = 20;
export const BASEMAP_OVERZOOM = 1;

// AWS Terrarium has missing/corrupted z=14 seam pixels in parts of Europe (e.g. Tatras);
// z=13 (~12 m/px) is complete and overzooms cleanly in MapLibre.
export const DEM_MAX_ZOOM = 13;
export const HIKING_OVERLAY_MAX_ZOOM = 18;
export const VECTOR_TRAILS_MAX_ZOOM = 14;

export function resolveActiveBasemapId(
  currentBasemap: string,
  config: Pick<MapConfig, "basemaps">,
): string {
  const currentValid = config.basemaps.some(
    (b) => b.id === currentBasemap && b.enabled,
  );
  if (currentValid) {
    return currentBasemap;
  }
  return config.basemaps.find((b) => b.enabled)?.id ?? currentBasemap;
}

export function clampBasemapMaxZoom(maxZoom: number): number {
  const n = Number.isFinite(maxZoom) ? Math.round(maxZoom) : DEFAULT_PROVIDER_MAX_ZOOM;
  return Math.min(Math.max(n, 1), MAX_ZOOM_LIMIT);
}

export function computeCameraMaxZoom(
  basemap?: Pick<BasemapProvider, "max_zoom"> | null,
): number {
  if (!basemap) return DEFAULT_PROVIDER_MAX_ZOOM;
  const nativeMax = clampBasemapMaxZoom(basemap.max_zoom);
  const softOverzoom = Math.min(
    nativeMax + BASEMAP_OVERZOOM,
    MAX_CAMERA_OVERZOOM_CAP,
  );
  return Math.min(Math.max(nativeMax, softOverzoom), MAX_ZOOM_LIMIT);
}

export function basemapSourceSignature(
  b: Pick<BasemapProvider, "url" | "tile_size" | "max_zoom" | "attribution">,
): string {
  return `${b.url}|${b.tile_size}|${clampBasemapMaxZoom(b.max_zoom)}|${b.attribution}`;
}

export function createRasterStyle(
  basemaps: BasemapProvider[],
  activeId: string,
): StyleSpecification {
  const sources: StyleSpecification["sources"] = {};
  const layers: StyleSpecification["layers"] = [];

  for (const b of basemaps) {
    if (b.kind !== "raster") continue;
    sources[`base-${b.id}`] = {
      type: "raster",
      tiles: [b.url],
      tileSize: b.tile_size,
      maxzoom: clampBasemapMaxZoom(b.max_zoom),
      attribution: b.attribution,
    };
    layers.push({
      id: `base-${b.id}`,
      type: "raster",
      source: `base-${b.id}`,
      layout: { visibility: b.id === activeId ? "visible" : "none" },
      paint: { "raster-fade-duration": 150 },
    });
  }

  return { version: 8, sources, layers };
}