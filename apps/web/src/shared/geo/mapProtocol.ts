import * as maplibregl from "maplibre-gl";
import { Protocol } from "pmtiles";

let registered = false;

/**
 * Registers the `pmtiles://` MapLibre protocol once per browser session so
 * multiple MapLibre instances (main map + 3D Studio crop mini-map) never
 * race over adding/removing the shared protocol handler.
 */
export function ensurePmtilesProtocol() {
  if (registered) return;
  const protocol = new Protocol();
  maplibregl.addProtocol("pmtiles", protocol.tile);
  registered = true;
}
