import type * as maplibregl from "maplibre-gl";
import { DEM_MAX_ZOOM, HIKING_OVERLAY_MAX_ZOOM } from "@/shared/geo/mapStyles";
import type { MapConfig, MapLayersState } from "@/shared/geo/mapTypes";
import { MAP_SEMANTIC_COLORS } from "@/shared/geo/routeColors";
import { ensureVectorTrailsLayer } from "@/shared/geo/trailsAsset";
export {
  setLayerVisibility,
  syncBasemapSources,
  syncLayerVisibility,
  syncRouteColorPaint,
} from "./basemapSync";

const EMPTY_FC = { type: "FeatureCollection" as const, features: [] };

export interface OverlayInitState {
  is3D: boolean;
  exaggeration: number;
  layers: MapLayersState;
  showAllRoutes: boolean;
  routeColor: string;
  displayRouteColor: string;
}

function ensureGeoJsonSource(m: maplibregl.Map, id: string): void {
  if (!m.getSource(id)) {
    m.addSource(id, { type: "geojson", data: EMPTY_FC });
  }
}

export function setupMapOverlays(
  m: maplibregl.Map,
  cfg: MapConfig,
  init: OverlayInitState,
): void {
  for (const demId of ["terrainDem", "hillshadeDem"] as const) {
    if (!m.getSource(demId)) {
      m.addSource(demId, {
        type: "raster-dem",
        tiles: [cfg.dem_url],
        encoding: "terrarium",
        tileSize: 256,
        maxzoom: DEM_MAX_ZOOM,
      });
    }
  }

  if (init.is3D) {
    m.setTerrain({ source: "terrainDem", exaggeration: init.exaggeration });
  }

  if (!m.getLayer("hillshade-layer")) {
    m.addLayer({
      id: "hillshade-layer",
      type: "hillshade",
      source: "hillshadeDem",
      layout: { visibility: init.layers.hillshade ? "visible" : "none" },
      paint: { "hillshade-shadow-color": "#473B24" },
    });
  }

  if (!m.getSource("trails-hiking")) {
    m.addSource("trails-hiking", {
      type: "raster",
      tiles: [cfg.hiking_overlay_url],
      tileSize: 256,
      maxzoom: HIKING_OVERLAY_MAX_ZOOM,
    });
  }

  if (!m.getLayer("trails-hiking-layer")) {
    m.addLayer({
      id: "trails-hiking-layer",
      type: "raster",
      source: "trails-hiking",
      layout: { visibility: init.layers.trailsHiking ? "visible" : "none" },
      paint: { "raster-fade-duration": 150 },
    });
  }

  ensureVectorTrailsLayer(m, {
    sourceId: "trails-vector",
    layerId: "trails-vector-layer",
    visible: init.layers.trailsVector,
    lineWidth: 2.5,
    useOffset: true,
  });

  const allVis = init.showAllRoutes ? "visible" : "none";
  ensureGeoJsonSource(m, "all-routes");
  if (!m.getLayer("all-routes-casing")) {
    m.addLayer({
      id: "all-routes-casing",
      type: "line",
      source: "all-routes",
      layout: {
        "line-join": "round",
        "line-cap": "round",
        visibility: allVis,
      },
      paint: { "line-color": MAP_SEMANTIC_COLORS.canvas, "line-width": 5.5, "line-opacity": 0.52 },
    });
  }
  if (!m.getLayer("all-routes-line")) {
    m.addLayer({
      id: "all-routes-line",
      type: "line",
      source: "all-routes",
      layout: {
        "line-join": "round",
        "line-cap": "round",
        visibility: allVis,
      },
      paint: {
        "line-color": [
          "match",
          ["get", "status"],
          "printed",
          MAP_SEMANTIC_COLORS.success,
          "planned",
          MAP_SEMANTIC_COLORS.warning,
          init.displayRouteColor,
        ],
        "line-width": 3,
        "line-opacity": 0.82,
      },
    });
  }

  const routeVis = init.layers.route ? "visible" : "none";
  ensureGeoJsonSource(m, "route-trim-discarded");
  if (!m.getLayer("route-trim-discarded-layer")) {
    m.addLayer({
      id: "route-trim-discarded-layer",
      type: "line",
      source: "route-trim-discarded",
      layout: {
        "line-join": "round",
        "line-cap": "round",
        visibility: routeVis,
      },
      paint: {
        "line-color": MAP_SEMANTIC_COLORS.inkMuted,
        "line-width": 3.5,
        "line-opacity": 0.65,
        "line-dasharray": [2, 2],
      },
    });
  }

  ensureGeoJsonSource(m, "route-line");
  if (!m.getLayer("route-line-casing")) {
    m.addLayer({
      id: "route-line-casing",
      type: "line",
      source: "route-line",
      layout: {
        "line-join": "round",
        "line-cap": "round",
        visibility: routeVis,
      },
      paint: { "line-color": MAP_SEMANTIC_COLORS.white, "line-width": 7, "line-opacity": 0.9 },
    });
  }
  if (!m.getLayer("route-line-layer")) {
    m.addLayer({
      id: "route-line-layer",
      type: "line",
      source: "route-line",
      layout: {
        "line-join": "round",
        "line-cap": "round",
        visibility: routeVis,
      },
      paint: { "line-color": init.routeColor, "line-width": 4 },
    });
  }

  ensureGeoJsonSource(m, "route-waypoints");
  if (!m.getLayer("route-waypoints-layer")) {
    m.addLayer({
      id: "route-waypoints-layer",
      type: "circle",
      source: "route-waypoints",
      layout: { visibility: routeVis },
      paint: {
        "circle-radius": ["match", ["get", "role"], "start", 7.5, "end", 7.5, 6],
        "circle-color": [
          "match",
          ["get", "role"],
          "start",
          MAP_SEMANTIC_COLORS.success,
          "end",
          init.routeColor,
          MAP_SEMANTIC_COLORS.white,
        ],
        "circle-stroke-width": 2.5,
        "circle-stroke-color": [
          "match",
          ["get", "role"],
          "start",
          MAP_SEMANTIC_COLORS.white,
          "end",
          MAP_SEMANTIC_COLORS.white,
          init.routeColor,
        ],
      },
    });
  }

  ensureGeoJsonSource(m, "route-pois");
  if (!m.getLayer("route-pois-layer")) {
    m.addLayer({
      id: "route-pois-layer",
      type: "circle",
      source: "route-pois",
      layout: { visibility: routeVis },
      paint: {
        "circle-radius": [
          "case",
          ["==", ["get", "highlighted"], true],
          7.5,
          4.5,
        ],
        "circle-color": [
          "match",
          ["get", "kind"],
          "hut",
          MAP_SEMANTIC_COLORS.info,
          "saddle",
          MAP_SEMANTIC_COLORS.success,
          MAP_SEMANTIC_COLORS.warning,
        ],
        "circle-stroke-width": [
          "case",
          ["==", ["get", "highlighted"], true],
          2.5,
          1.5,
        ],
        "circle-stroke-color": MAP_SEMANTIC_COLORS.white,
      },
    });
  }

  ensureGeoJsonSource(m, "route-hover-point");
  if (!m.getLayer("route-hover-halo")) {
    m.addLayer({
      id: "route-hover-halo",
      type: "circle",
      source: "route-hover-point",
      layout: { visibility: routeVis },
      paint: { "circle-radius": 11, "circle-color": init.routeColor, "circle-opacity": 0.28 },
    });
  }
  if (!m.getLayer("route-hover-layer")) {
    m.addLayer({
      id: "route-hover-layer",
      type: "circle",
      source: "route-hover-point",
      layout: { visibility: routeVis },
      paint: {
        "circle-radius": 5.5,
        "circle-color": init.routeColor,
        "circle-stroke-width": 2,
        "circle-stroke-color": MAP_SEMANTIC_COLORS.white,
      },
    });
  }

  ensureGeoJsonSource(m, "search-place-point");
  if (!m.getLayer("search-place-halo")) {
    m.addLayer({
      id: "search-place-halo",
      type: "circle",
      source: "search-place-point",
      paint: {
        "circle-radius": 14,
        "circle-color": MAP_SEMANTIC_COLORS.accent,
        "circle-opacity": 0.22,
      },
    });
  }
  if (!m.getLayer("search-place-layer")) {
    m.addLayer({
      id: "search-place-layer",
      type: "circle",
      source: "search-place-point",
      paint: {
        "circle-radius": 6.5,
        "circle-color": MAP_SEMANTIC_COLORS.accent,
        "circle-stroke-width": 2.5,
        "circle-stroke-color": MAP_SEMANTIC_COLORS.white,
      },
    });
  }
}
