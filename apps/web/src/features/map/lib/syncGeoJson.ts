import * as maplibregl from "maplibre-gl";
import { splitRouteCoordsForTrimPreview } from "@/shared/geo/elevation";
import type { RouteHoverPoint } from "@/shared/geo/elevation";
import type { PlaceResult, RouteProfilePlace } from "../api/placesApi";
import type { RouteGeometrySummary } from "@/features/routes/api/routesApi";
import { setLayerVisibility } from "./layers";

export function buildWaypointGeoJson(wps: [number, number][]) {
  return {
    type: "FeatureCollection" as const,
    features: wps.map((c, index) => ({
      type: "Feature" as const,
      properties: {
        index,
        role: index === 0 ? "start" : index === wps.length - 1 ? "end" : "via",
      },
      geometry: { type: "Point" as const, coordinates: c },
    })),
  };
}

export function syncRouteAndWaypointsGeoJson(
  m: maplibregl.Map,
  coords: [number, number][],
  waypoints: [number, number][],
  trimRange: [number, number] | null,
  cumDistances: number[],
  totalRefM: number,
): void {
  const lineSrc = m.getSource("route-line") as
    | maplibregl.GeoJSONSource
    | undefined;
  const discardedSrc = m.getSource("route-trim-discarded") as
    | maplibregl.GeoJSONSource
    | undefined;
  const wpSrc = m.getSource("route-waypoints") as
    | maplibregl.GeoJSONSource
    | undefined;

  if (trimRange && coords.length >= 2) {
    const split = splitRouteCoordsForTrimPreview(
      coords,
      cumDistances,
      totalRefM,
      trimRange[0],
      trimRange[1],
    );
    lineSrc?.setData({
      type: "FeatureCollection",
      features:
        split.kept.length >= 2
          ? [
              {
                type: "Feature",
                properties: {},
                geometry: { type: "LineString", coordinates: split.kept },
              },
            ]
          : [],
    });

    discardedSrc?.setData({
      type: "FeatureCollection",
      features: [split.headDiscarded, split.tailDiscarded]
        .filter((seg) => seg.length >= 2)
        .map((seg) => ({
          type: "Feature" as const,
          properties: {},
          geometry: { type: "LineString" as const, coordinates: seg },
        })),
    });

    const trimMarkers: [number, number][] =
      split.kept.length >= 2
        ? [split.kept[0], split.kept[split.kept.length - 1]]
        : [];
    wpSrc?.setData({
      type: "FeatureCollection",
      features: trimMarkers.map((c, index) => ({
        type: "Feature",
        properties: { index, role: index === 0 ? "start" : "end" },
        geometry: { type: "Point", coordinates: c },
      })),
    });
    return;
  }

  discardedSrc?.setData({ type: "FeatureCollection", features: [] });
  lineSrc?.setData({
    type: "FeatureCollection",
    features:
      coords.length >= 2
        ? [
            {
              type: "Feature",
              properties: {},
              geometry: { type: "LineString", coordinates: coords },
            },
          ]
        : [],
  });
  wpSrc?.setData(buildWaypointGeoJson(waypoints));
}

export function syncRoutePoisGeoJson(
  m: maplibregl.Map,
  pois: RouteProfilePlace[],
  hoveredId: string | null,
): void {
  const poiSrc = m.getSource("route-pois") as
    | maplibregl.GeoJSONSource
    | undefined;
  poiSrc?.setData({
    type: "FeatureCollection",
    features: pois.map((poi) => ({
      type: "Feature",
      properties: {
        id: poi.id,
        name: poi.name,
        kind: poi.kind,
        highlighted: hoveredId === poi.id,
      },
      geometry: { type: "Point", coordinates: [poi.lon, poi.lat] },
    })),
  });
}

export function syncHoverPointGeoJson(
  m: maplibregl.Map,
  hp: RouteHoverPoint | null,
): void {
  const hoverSrc = m.getSource("route-hover-point") as
    | maplibregl.GeoJSONSource
    | undefined;
  hoverSrc?.setData({
    type: "FeatureCollection",
    features: hp
      ? [
          {
            type: "Feature",
            properties: {},
            geometry: { type: "Point", coordinates: hp.coord },
          },
        ]
      : [],
  });
}

export function syncSearchPlaceGeoJson(
  m: maplibregl.Map,
  place: PlaceResult | null,
): void {
  const placeSrc = m.getSource("search-place-point") as
    | maplibregl.GeoJSONSource
    | undefined;
  placeSrc?.setData({
    type: "FeatureCollection",
    features: place
      ? [
          {
            type: "Feature",
            properties: { name: place.name },
            geometry: { type: "Point", coordinates: [place.lon, place.lat] },
          },
        ]
      : [],
  });
}

export function syncAllRoutesGeoJson(
  m: maplibregl.Map,
  visible: boolean,
  geometries: RouteGeometrySummary[],
  activeId: string | null,
  allowedIds: Set<string>,
): void {
  setLayerVisibility(m, "all-routes-casing", visible);
  setLayerVisibility(m, "all-routes-line", visible);

  const allSrc = m.getSource("all-routes") as
    | maplibregl.GeoJSONSource
    | undefined;
  if (!allSrc) return;

  if (!visible) {
    allSrc.setData({ type: "FeatureCollection", features: [] });
    return;
  }

  allSrc.setData({
    type: "FeatureCollection",
    features: geometries
      .filter(
        (g) => g.id !== activeId && allowedIds.has(g.id) && g.coords.length >= 2,
      )
      .map((g) => ({
        type: "Feature" as const,
        properties: {
          id: g.id,
          name: g.name,
          distance_km: g.distance_km,
          print_count: g.print_count,
          planned_for_print: g.planned_for_print,
          tags_str: (g.tags ?? []).slice(0, 3).join(", "),
          status:
            g.print_count > 0
              ? "printed"
              : g.planned_for_print
                ? "planned"
                : "default",
        },
        geometry: { type: "LineString" as const, coordinates: g.coords },
      })),
  });
}

export function fitMapToAllRoutes(
  m: maplibregl.Map,
  geometries: RouteGeometrySummary[],
  allowedIds: Set<string>,
): void {
  let bounds: maplibregl.LngLatBounds | null = null;
  for (const g of geometries) {
    if (!allowedIds.has(g.id)) continue;
    for (const c of g.coords) {
      if (!bounds) {
        bounds = new maplibregl.LngLatBounds(c, c);
      } else {
        bounds.extend(c);
      }
    }
  }
  if (bounds) {
    m.fitBounds(bounds, { padding: 70, maxZoom: 13 });
  }
}

export function fitMapToRoute(
  m: maplibregl.Map,
  coords: [number, number][],
): void {
  if (coords.length < 2) return;
  const bounds = coords.reduce(
    (b, c) => b.extend(c),
    new maplibregl.LngLatBounds(coords[0], coords[0]),
  );
  m.fitBounds(bounds, {
    padding: 60,
    maxZoom: Math.min(16, m.getMaxZoom()),
  });
}
