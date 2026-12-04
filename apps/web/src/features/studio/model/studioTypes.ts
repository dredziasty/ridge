export type PrintMode = "inlay" | "multicolor";
export type DemSourceMode = "auto" | "terrarium";
export type DemSourceUsed = "gugik" | "hybrid" | "terrarium";
export type BaseShape = "rectangle" | "rounded_rect" | "circle" | "hexagon";
export type LabelPlacement = "front_plaque" | "bottom_deboss";
export type MountType =
  | "none"
  | "magnet_center"
  | "magnet_dual"
  | "magnet_quad"
  | "keyhole";
export type PeakMarkerStyle = "cone" | "cross" | "pin";

export interface PeakMarkerGeo {
  id: string;
  name: string;
  lon: number;
  lat: number;
  elevation_m?: number | null;
}

export interface PeakMarkersOptions {
  enabled: boolean;
  style: PeakMarkerStyle;
  height_mm: number;
  size_mm: number;
  points_local_m: [number, number][];
  points_geo: PeakMarkerGeo[];
}

export interface RoutePlace {
  id: string;
  name: string;
  kind: "peak" | "hut" | "saddle" | string;
  elevation_m: number | null;
  lon: number;
  lat: number;
  x_m: number;
  y_m: number;
  distance_to_route_m: number;
  on_route: boolean;
  importance: number;
}

export interface RoutePlacesResponse {
  items: RoutePlace[];
  indexed: boolean;
}

export interface LabelOptions {
  enabled: boolean;
  title: string;
  subtitle: string;
  placement: LabelPlacement;
  font_size_mm: number;
  depth_mm: number;
}

export interface RouteDemData {
  cols: number;
  rows: number;
  widthM: number;
  depthM: number;
  elevationsM: Float32Array;
  routeXyM: Float32Array;
  waterMask: Uint8Array | null;
  demSourceUsed: DemSourceUsed;
}

export interface InlayOptions {
  size_mm: number;
  base_mm: number;
  z_scale: number;
  margin_pct: number;
  insert_width_mm: number;
  clearance_mm: number;
  protrude_mm: number;
  magnet_enabled: boolean;
  mount_type: MountType;
  magnet_diameter_mm: number;
  magnet_depth_mm: number;
  shape: BaseShape;
  corner_radius_mm: number;
  keychain_hole_enabled: boolean;
  keychain_hole_diameter_mm: number;
  rotation_deg: number;
  offset_x_pct: number;
  offset_y_pct: number;
  square_crop: boolean;
  label: LabelOptions;
  peak_markers: PeakMarkersOptions;
}

export interface ColorOptions {
  enable_rock: boolean;
  rock_min_elevation_m: number;
  rock_min_slope_deg: number;
  enable_water: boolean;
  water_level_pct: number;
  color_depth_mm: number;
}

export interface MaterialPalette {
  terrain: string;
  rock: string;
  water: string;
  label: string;
}

export interface StudioConfig {
  mode: PrintMode;
  inlayOptions: Partial<InlayOptions>;
  colorOptions: Partial<ColorOptions>;
  palette: Partial<MaterialPalette>;
  baseColor: string;
  insertColor: string;
  activePresetId?: string | null;
  demSource?: DemSourceMode;
}

export interface DemCropQuery {
  marginPct: number;
  rotationDeg: number;
  offsetXPct: number;
  offsetYPct: number;
  squareCrop: boolean;
}

export {
  computeOptimalRotationDeg,
  estimatePlaFilament,
  type FilamentEstimate,
} from "./studioMath";

export const DEFAULT_LABEL_OPTIONS: LabelOptions = {
  enabled: false,
  title: "",
  subtitle: "",
  placement: "front_plaque",
  font_size_mm: 5.5,
  depth_mm: 0.8,
};

export const DEFAULT_PEAK_MARKERS_OPTIONS: PeakMarkersOptions = {
  enabled: false,
  style: "cone",
  height_mm: 2.4,
  size_mm: 2.6,
  points_local_m: [],
  points_geo: [],
};

export const VALID_MOUNT_TYPES: readonly MountType[] = [
  "none",
  "magnet_center",
  "magnet_dual",
  "magnet_quad",
  "keyhole",
];

export function resolveMountType(
  raw?: Partial<Pick<InlayOptions, "mount_type" | "magnet_enabled">> | null,
): MountType {
  if (
    raw?.mount_type &&
    (VALID_MOUNT_TYPES as readonly string[]).includes(raw.mount_type)
  ) {
    return raw.mount_type;
  }
  if (typeof raw?.magnet_enabled === "boolean") {
    return raw.magnet_enabled ? "magnet_center" : "none";
  }
  return "magnet_center";
}

export function isMagnetMount(mount: MountType): boolean {
  return (
    mount === "magnet_center" ||
    mount === "magnet_dual" ||
    mount === "magnet_quad"
  );
}

export const DEFAULT_INLAY_OPTIONS: InlayOptions = {
  size_mm: 110,
  base_mm: 5.0,
  z_scale: 1.5,
  margin_pct: 15,
  insert_width_mm: 2.4,
  clearance_mm: 0.2,
  protrude_mm: 0.6,
  magnet_enabled: true,
  mount_type: "magnet_center",
  magnet_diameter_mm: 10,
  magnet_depth_mm: 2.2,
  shape: "rectangle",
  corner_radius_mm: 8,
  keychain_hole_enabled: false,
  keychain_hole_diameter_mm: 4.5,
  rotation_deg: 0,
  offset_x_pct: 0,
  offset_y_pct: 0,
  square_crop: false,
  label: { ...DEFAULT_LABEL_OPTIONS },
  peak_markers: {
    ...DEFAULT_PEAK_MARKERS_OPTIONS,
    points_local_m: [],
    points_geo: [],
  },
};

export const DEFAULT_COLOR_OPTIONS: ColorOptions = {
  enable_rock: true,
  rock_min_elevation_m: 1550,
  rock_min_slope_deg: 30,
  enable_water: true,
  water_level_pct: 0,
  color_depth_mm: 1.2,
};

export const DEFAULT_PALETTE: MaterialPalette = {
  terrain: "#5f7a54",
  rock: "#8e949e",
  water: "#3b82f6",
  label: "#f8fafc",
};
