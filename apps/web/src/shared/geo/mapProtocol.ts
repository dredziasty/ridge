import * as maplibregl from "maplibre-gl";
import maplibreWorkerUrl from "maplibre-gl/dist/maplibre-gl-worker.mjs?url";
import { Protocol } from "pmtiles";

let registered = false;

/**
 * Registers the MapLibre Web Worker URL (required for production Vite builds)
 * and the `pmtiles://` protocol once per browser session so multiple MapLibre
 * instances (main map + 3D Studio crop mini-map) share one setup cleanly.
 */
export function ensurePmtilesProtocol() {
  if (registered) return;
  maplibregl.setWorkerUrl(maplibreWorkerUrl);
  const protocol = new Protocol();
  maplibregl.addProtocol("pmtiles", protocol.tile);
  registered = true;
}
