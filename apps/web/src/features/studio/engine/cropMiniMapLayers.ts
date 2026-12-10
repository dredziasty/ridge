import type * as maplibregl from "maplibre-gl";
import {
  DEFAULT_DISPLAY_ROUTE_COLOR,
  MAP_SEMANTIC_COLORS,
} from "@/shared/geo/routeColors";
import { ensureVectorTrailsLayer } from "@/shared/geo/trailsAsset";
import type { CropFootprintGeometry } from "./cropFootprint";
import type { BaseShape, RoutePlace } from "../model/studioTypes";

const EMPTY_FC = { type: "FeatureCollection" as const, features: [] };

export function setupCropMiniMapLayers(
  m: maplibregl.Map,
  routeColor: string = DEFAULT_DISPLAY_ROUTE_COLOR,
): void {
  ensureVectorTrailsLayer(m, {
    sourceId: "mini-trails",
    layerId: "mini-trails-layer",
    lineWidth: 1.6,
    lineOpacity: 0.75,
  });

  if (!m.getSource("mini-crop-outer")) {
    m.addSource("mini-crop-outer", { type: "geojson", data: EMPTY_FC });
  }
  if (!m.getLayer("mini-crop-outer-line")) {
    m.addLayer({
      id: "mini-crop-outer-line",
      type: "line",
      source: "mini-crop-outer",
      paint: {
        "line-color": MAP_SEMANTIC_COLORS.inkMuted,
        "line-width": 1.2,
        "line-dasharray": [3, 2],
        "line-opacity": 0.75,
      },
    });
  }

  if (!m.getSource("mini-crop-shape")) {
    m.addSource("mini-crop-shape", { type: "geojson", data: EMPTY_FC });
  }
  if (!m.getLayer("mini-crop-fill")) {
    m.addLayer({
      id: "mini-crop-fill",
      type: "fill",
      source: "mini-crop-shape",
      paint: {
        "fill-color": MAP_SEMANTIC_COLORS.accent,
        "fill-opacity": 0.14,
      },
    });
  }
  if (!m.getLayer("mini-crop-outline")) {
    m.addLayer({
      id: "mini-crop-outline",
      type: "line",
      source: "mini-crop-shape",
      paint: {
        "line-color": MAP_SEMANTIC_COLORS.accent,
        "line-width": 2.4,
      },
    });
  }

  if (!m.getSource("mini-front-edge")) {
    m.addSource("mini-front-edge", { type: "geojson", data: EMPTY_FC });
  }
  if (!m.getLayer("mini-front-edge-line")) {
    m.addLayer({
      id: "mini-front-edge-line",
      type: "line",
      source: "mini-front-edge",
      layout: { "line-cap": "round" },
      paint: {
        "line-color": MAP_SEMANTIC_COLORS.info,
        "line-width": 4,
      },
    });
  }

  if (!m.getSource("mini-route")) {
    m.addSource("mini-route", { type: "geojson", data: EMPTY_FC });
  }
  if (!m.getLayer("mini-route-casing")) {
    m.addLayer({
      id: "mini-route-casing",
      type: "line",
      source: "mini-route",
      layout: { "line-join": "round", "line-cap": "round" },
      paint: {
        "line-color": MAP_SEMANTIC_COLORS.white,
        "line-width": 4.2,
        "line-opacity": 0.9,
      },
    });
  }
  if (!m.getLayer("mini-route-line")) {
    m.addLayer({
      id: "mini-route-line",
      type: "line",
      source: "mini-route",
      layout: { "line-join": "round", "line-cap": "round" },
      paint: {
        "line-color": routeColor,
        "line-width": 2.4,
      },
    });
  }

  if (!m.getSource("mini-places")) {
    m.addSource("mini-places", { type: "geojson", data: EMPTY_FC });
  }
  if (!m.getLayer("mini-places-layer")) {
    m.addLayer({
      id: "mini-places-layer",
      type: "circle",
      source: "mini-places",
      paint: {
        "circle-radius": ["case", ["==", ["get", "selected"], true], 6, 4],
        "circle-color": [
          "case",
          ["==", ["get", "selected"], true],
          MAP_SEMANTIC_COLORS.accent,
          [
            "match",
            ["get", "kind"],
            "hut",
            MAP_SEMANTIC_COLORS.info,
            "saddle",
            MAP_SEMANTIC_COLORS.success,
            MAP_SEMANTIC_COLORS.warning,
          ],
        ],
        "circle-stroke-width": 1.5,
        "circle-stroke-color": MAP_SEMANTIC_COLORS.white,
      },
    });
  }
}

export function syncMiniMapRouteColor(
  map: maplibregl.Map,
  routeColor: string,
): void {
  if (map.getLayer("mini-route-line")) {
    map.setPaintProperty("mini-route-line", "line-color", routeColor);
  }
}

export function syncCropFootprintLayers(
  map: maplibregl.Map,
  footprint: CropFootprintGeometry | null,
  routeCoords: [number, number][],
  shape: BaseShape,
): void {
  const outerSrc = map.getSource("mini-crop-outer") as
    | maplibregl.GeoJSONSource
    | undefined;
  const shapeSrc = map.getSource("mini-crop-shape") as
    | maplibregl.GeoJSONSource
    | undefined;
  const frontSrc = map.getSource("mini-front-edge") as
    | maplibregl.GeoJSONSource
    | undefined;
  const routeSrc = map.getSource("mini-route") as
    | maplibregl.GeoJSONSource
    | undefined;

  routeSrc?.setData({
    type: "FeatureCollection",
    features:
      routeCoords.length >= 2
        ? [
            {
              type: "Feature",
              properties: {},
              geometry: { type: "LineString", coordinates: routeCoords },
            },
          ]
        : [],
  });

  if (!footprint) {
    outerSrc?.setData(EMPTY_FC);
    shapeSrc?.setData(EMPTY_FC);
    frontSrc?.setData(EMPTY_FC);
    return;
  }

  outerSrc?.setData({
    type: "FeatureCollection",
    features:
      shape !== "rectangle"
        ? [
            {
              type: "Feature",
              properties: {},
              geometry: { type: "LineString", coordinates: footprint.outerBoxRing },
            },
          ]
        : [],
  });

  shapeSrc?.setData({
    type: "FeatureCollection",
    features: [
      {
        type: "Feature",
        properties: {},
        geometry: { type: "Polygon", coordinates: [footprint.shapeRing] },
      },
    ],
  });

  frontSrc?.setData({
    type: "FeatureCollection",
    features: [
      {
        type: "Feature",
        properties: {},
        geometry: { type: "LineString", coordinates: footprint.frontEdge },
      },
    ],
  });
}

export function syncMiniMapPlaces(
  map: maplibregl.Map,
  places: RoutePlace[],
  selected: Set<string>,
): void {
  const src = map.getSource("mini-places") as
    | maplibregl.GeoJSONSource
    | undefined;
  src?.setData({
    type: "FeatureCollection",
    features: places.map((p) => ({
      type: "Feature",
      properties: {
        id: p.id,
        name: p.name,
        kind: p.kind,
        elevation_m: p.elevation_m,
        selected: selected.has(p.id),
      },
      geometry: { type: "Point", coordinates: [p.lon, p.lat] },
    })),
  });
}

export function buildMiniPlacePopupNode(
  name: string,
  elevationM: unknown,
): HTMLDivElement {
  const el = document.createElement("div");
  el.style.fontSize = "11px";
  el.style.fontWeight = "600";
  el.style.color = MAP_SEMANTIC_COLORS.ink;
  el.style.background = MAP_SEMANTIC_COLORS.surface;
  el.style.border = `1px solid ${MAP_SEMANTIC_COLORS.line}`;
  el.style.borderRadius = "4px";
  el.style.padding = "3px 6px";
  const elev = elevationM ? ` · ${String(elevationM)} m` : "";
  el.textContent = `${name}${elev}`;
  return el;
}
