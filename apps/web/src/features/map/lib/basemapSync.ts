import type * as maplibregl from "maplibre-gl";
import {
  basemapSourceSignature,
  clampBasemapMaxZoom,
} from "@/shared/geo/mapStyles";
import type { BasemapProvider, MapLayersState } from "@/shared/geo/mapTypes";

export function setLayerVisibility(
  m: maplibregl.Map,
  layerId: string,
  visible: boolean,
): void {
  if (m.getLayer(layerId)) {
    m.setLayoutProperty(layerId, "visibility", visible ? "visible" : "none");
  }
}

export function syncBasemapSources(
  m: maplibregl.Map,
  basemaps: BasemapProvider[],
  activeBasemapId: string,
  appliedSignatures: Map<string, string>,
): void {
  const activeIds = new Set<string>();
  const beforeLayer = m.getLayer("hillshade-layer")
    ? "hillshade-layer"
    : undefined;

  for (const b of basemaps) {
    if (b.kind !== "raster") continue;
    const id = `base-${b.id}`;
    const sig = basemapSourceSignature(b);
    activeIds.add(id);

    if (m.getSource(id) && appliedSignatures.get(id) === sig) continue;
    if (m.getLayer(id)) m.removeLayer(id);
    if (m.getSource(id)) m.removeSource(id);

    m.addSource(id, {
      type: "raster",
      tiles: [b.url],
      tileSize: b.tile_size,
      maxzoom: clampBasemapMaxZoom(b.max_zoom),
      attribution: b.attribution,
    });
    m.addLayer(
      {
        id,
        type: "raster",
        source: id,
        layout: { visibility: b.id === activeBasemapId ? "visible" : "none" },
        paint: { "raster-fade-duration": 150 },
      },
      beforeLayer,
    );
    appliedSignatures.set(id, sig);
  }

  for (const id of [...appliedSignatures.keys()]) {
    if (activeIds.has(id)) continue;
    if (m.getLayer(id)) m.removeLayer(id);
    if (m.getSource(id)) m.removeSource(id);
    appliedSignatures.delete(id);
  }
}

export function syncLayerVisibility(
  m: maplibregl.Map,
  layers: MapLayersState,
): void {
  setLayerVisibility(m, "hillshade-layer", layers.hillshade);
  setLayerVisibility(m, "trails-vector-layer", layers.trailsVector);
  setLayerVisibility(m, "trails-hiking-layer", layers.trailsHiking);
  for (const routeLayer of [
    "route-trim-discarded-layer",
    "route-line-casing",
    "route-line-layer",
    "route-waypoints-layer",
    "route-pois-layer",
    "route-hover-halo",
    "route-hover-layer",
  ]) {
    setLayerVisibility(m, routeLayer, layers.route);
  }
  const photosVis = layers.route && layers.photos;
  for (const photoLayer of [
    "route-photos-clusters",
    "route-photos-halo",
    "route-photos-pins",
  ]) {
    setLayerVisibility(m, photoLayer, photosVis);
  }
}

export function syncRouteColorPaint(m: maplibregl.Map, color: string): void {
  if (m.getLayer("route-line-layer")) {
    m.setPaintProperty("route-line-layer", "line-color", color);
  }
  if (m.getLayer("route-waypoints-layer")) {
    m.setPaintProperty("route-waypoints-layer", "circle-stroke-color", [
      "match",
      ["get", "role"],
      "start",
      "#ffffff",
      "end",
      "#ffffff",
      color,
    ]);
  }
}
