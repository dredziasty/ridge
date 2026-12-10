import type * as maplibregl from "maplibre-gl";
import { MAP_SEMANTIC_COLORS } from "@/shared/geo/routeColors";
import type { RoutePhoto } from "@/features/photos/model/photoTypes";
import { PHOTO_PIN_FALLBACK_ICON, photoPinIconId } from "./photoPinIcons";

const EMPTY_FC = { type: "FeatureCollection" as const, features: [] };

export function setupPhotoLayers(m: maplibregl.Map, visible: boolean): void {
  const vis = visible ? "visible" : "none";

  if (!m.getSource("route-photos")) {
    m.addSource("route-photos", {
      type: "geojson",
      data: EMPTY_FC,
      cluster: true,
      clusterMaxZoom: 14,
      clusterRadius: 36,
    });
  }

  if (!m.getLayer("route-photos-clusters")) {
    m.addLayer({
      id: "route-photos-clusters",
      type: "circle",
      source: "route-photos",
      filter: ["has", "point_count"],
      layout: { visibility: vis },
      paint: {
        "circle-color": MAP_SEMANTIC_COLORS.info,
        "circle-radius": [
          "step",
          ["get", "point_count"],
          14,
          5,
          17,
          15,
          20,
        ],
        "circle-stroke-width": 2.5,
        "circle-stroke-color": MAP_SEMANTIC_COLORS.white,
        "circle-opacity": 0.94,
      },
    });
  }

  if (!m.getLayer("route-photos-cluster-count")) {
    m.addLayer({
      id: "route-photos-cluster-count",
      type: "symbol",
      source: "route-photos",
      filter: ["has", "point_count"],
      layout: {
        visibility: vis,
        "text-field": "{point_count_abbreviated}",
        "text-size": 11,
        "text-allow-overlap": true,
      },
      paint: {
        "text-color": MAP_SEMANTIC_COLORS.white,
      },
    });
  }

  if (!m.getLayer("route-photos-halo")) {
    m.addLayer({
      id: "route-photos-halo",
      type: "circle",
      source: "route-photos",
      filter: [
        "all",
        ["!", ["has", "point_count"]],
        ["==", ["get", "highlighted"], true],
      ],
      layout: { visibility: vis },
      paint: {
        "circle-radius": 24,
        "circle-color": MAP_SEMANTIC_COLORS.accent,
        "circle-opacity": 0.35,
      },
    });
  }

  if (!m.getLayer("route-photos-pins")) {
    m.addLayer({
      id: "route-photos-pins",
      type: "symbol",
      source: "route-photos",
      filter: ["!", ["has", "point_count"]],
      layout: {
        visibility: vis,
        "icon-image": [
          "case",
          ["==", ["get", "icon_ready"], true],
          ["concat", "photo-pin-", ["get", "id"]],
          PHOTO_PIN_FALLBACK_ICON,
        ],
        "icon-size": [
          "case",
          ["==", ["get", "highlighted"], true],
          1.18,
          1.0,
        ],
        "icon-allow-overlap": true,
        "icon-ignore-placement": true,
      },
    });
  }
}

export function syncRoutePhotosGeoJson(
  m: maplibregl.Map,
  photos: RoutePhoto[],
  hoveredPhotoId: string | null,
  selectedPhotoId: string | null,
): void {
  const src = m.getSource("route-photos") as
    | maplibregl.GeoJSONSource
    | undefined;
  if (!src) return;

  src.setData({
    type: "FeatureCollection",
    features: photos
      .filter((p) => p.lon !== null && p.lat !== null)
      .map((p) => ({
        type: "Feature" as const,
        properties: {
          id: p.id,
          status: p.status,
          thumb_url: p.thumb_url ?? "",
          taken_at: p.taken_at ?? "",
          filename: p.original_filename,
          highlighted: p.id === hoveredPhotoId || p.id === selectedPhotoId,
          icon_ready: m.hasImage(photoPinIconId(p.id)),
        },
        geometry: {
          type: "Point" as const,
          coordinates: [p.lon as number, p.lat as number],
        },
      })),
  });
}
