import type { MapConfig } from "@/shared/geo/mapTypes";

/**
 * Static public map tile configuration for unauthenticated demo mode.
 * Loaded directly from public HTTPS tile hosts without calling `/tiles/providers`
 * or the authenticated `/tiles` backend proxy.
 */
export const DEMO_MAP_CONFIG: MapConfig = {
  basemaps: [
    {
      id: "freemap",
      name: "Freemap.sk Outdoor (Karpaty @2x)",
      group: "Topographic",
      kind: "raster",
      url: "https://outdoor.tiles.freemap.sk/{z}/{x}/{y}@2x",
      tile_size: 256,
      max_zoom: 16,
      attribution: "© Freemap Slovakia, © OpenStreetMap",
      enabled: true,
    },
    {
      id: "opentopo",
      name: "OpenTopoMap (Topo)",
      group: "Topographic",
      kind: "raster",
      url: "https://a.tile.opentopomap.org/{z}/{x}/{y}.png",
      tile_size: 256,
      max_zoom: 15,
      attribution: "© OpenTopoMap, © OpenStreetMap",
      enabled: true,
    },
    {
      id: "esri",
      name: "Esri Satelita",
      group: "Satellite",
      kind: "raster",
      url: "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}",
      tile_size: 256,
      max_zoom: 17,
      attribution: "© Esri",
      enabled: true,
    },
    {
      id: "osm",
      name: "OpenStreetMap",
      group: "Standard",
      kind: "raster",
      url: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
      tile_size: 256,
      max_zoom: 18,
      attribution: "© OpenStreetMap contributors",
      enabled: true,
    },
  ],
  dem_url:
    "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png",
  hiking_overlay_url:
    "https://tile.waymarkedtrails.org/hiking/{z}/{x}/{y}.png",
  mtb_overlay_url: "https://tile.waymarkedtrails.org/mtb/{z}/{x}/{y}.png",
};
