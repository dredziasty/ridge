import type { Map as MapLibreMap, RequestTransformFunction } from "maplibre-gl";
import trailsPmtilesUrl from "../../../../../data/trails.pmtiles?url";
import { API_URL } from "@/shared/api/apiClient";
import { VECTOR_TRAILS_MAX_ZOOM } from "./mapStyles";

export { trailsPmtilesUrl };

export const TRAIL_COLOR_MATCH_EXPRESSION = [
  "match",
  ["get", "color"],
  "red",
  "#d62828",
  "blue",
  "#1d4ed8",
  "green",
  "#15803d",
  "yellow",
  "#eab308",
  "black",
  "#1f2937",
  "#ff7b00",
] as const;

export function createTileTransformRequest(
  useServerProxy = true,
): RequestTransformFunction {
  if (!useServerProxy) {
    return () => undefined;
  }
  return (url) => {
    if (url.startsWith("https://")) {
      return {
        url: `${API_URL}/tiles?url=${encodeURIComponent(url)}`,
        credentials: "include",
      };
    }
    return undefined;
  };
}

export function ensureVectorTrailsLayer(
  map: MapLibreMap,
  options: {
    sourceId: string;
    layerId: string;
    visible?: boolean;
    lineWidth?: number;
    lineOpacity?: number;
    useOffset?: boolean;
  },
): void {
  if (!map.getSource(options.sourceId)) {
    map.addSource(options.sourceId, {
      type: "vector",
      url: `pmtiles://${trailsPmtilesUrl}`,
      maxzoom: VECTOR_TRAILS_MAX_ZOOM,
    });
  }

  if (!map.getLayer(options.layerId)) {
    const paint: Record<string, unknown> = {
      "line-color": [...TRAIL_COLOR_MATCH_EXPRESSION],
      "line-width": options.lineWidth ?? 2.5,
    };
    if (options.lineOpacity !== undefined) {
      paint["line-opacity"] = options.lineOpacity;
    }
    if (options.useOffset) {
      paint["line-offset"] = ["*", ["number", ["get", "offset"], 0], 3.5];
    }

    map.addLayer({
      id: options.layerId,
      type: "line",
      source: options.sourceId,
      "source-layer": "trails",
      layout: {
        "line-join": "round",
        "line-cap": "round",
        ...(options.visible !== undefined
          ? { visibility: options.visible ? "visible" : "none" }
          : {}),
      },
      paint,
    });
  }
}
