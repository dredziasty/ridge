export interface BasemapProvider {
  id: string;
  name: string;
  group: string;
  kind: "raster" | "vector";
  url: string;
  tile_size: number;
  max_zoom: number;
  attribution: string;
  enabled: boolean;
}

export interface MapConfig {
  basemaps: BasemapProvider[];
  dem_url: string;
  hiking_overlay_url: string;
  mtb_overlay_url: string;
}

export interface MapLayersState {
  trailsVector: boolean;
  trailsHiking: boolean;
  hillshade: boolean;
  route: boolean;
  photos: boolean;
}
