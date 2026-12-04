import {
  DEFAULT_COLOR_OPTIONS,
  DEFAULT_INLAY_OPTIONS,
  DEFAULT_LABEL_OPTIONS,
  DEFAULT_PALETTE,
  DEFAULT_PEAK_MARKERS_OPTIONS,
  isMagnetMount,
  resolveMountType,
  type BaseShape,
  type ColorOptions,
  type InlayOptions,
  type LabelOptions,
  type LabelPlacement,
  type MaterialPalette,
  type PeakMarkerStyle,
  type PeakMarkersOptions,
  type PrintMode,
} from "./studioTypes";

export type PresetLabelConfig = Omit<LabelOptions, "title" | "subtitle">;
export type PresetPeakMarkersConfig = Omit<
  PeakMarkersOptions,
  "points_local_m" | "points_geo"
>;

export type PresetInlayConfig = Omit<
  InlayOptions,
  "rotation_deg" | "offset_x_pct" | "offset_y_pct" | "label" | "peak_markers"
> & {
  label: PresetLabelConfig;
  peak_markers: PresetPeakMarkersConfig;
};

export interface PresetConfig {
  mode: PrintMode;
  inlayOptions: PresetInlayConfig;
  colorOptions: ColorOptions;
  palette: MaterialPalette;
  baseColor: string;
  insertColor: string;
}

export interface StudioPreset {
  id: string;
  name: string;
  description: string;
  is_default: boolean;
  is_system: boolean;
  can_edit: boolean;
  config: PresetConfig;
  created_at: string;
  updated_at: string;
}

export interface CreatePresetPayload {
  name: string;
  description?: string;
  is_default?: boolean;
  is_system?: boolean;
  config: PresetConfig;
}

export interface UpdatePresetPayload {
  name?: string;
  description?: string;
  is_default?: boolean;
  config?: PresetConfig;
}

export interface StudioSnapshotInput {
  mode: PrintMode;
  inlayOptions: InlayOptions;
  colorOptions: ColorOptions;
  palette: MaterialPalette;
  baseColor: string;
  insertColor: string;
}

const VALID_SHAPES: readonly BaseShape[] = [
  "rectangle",
  "rounded_rect",
  "circle",
  "hexagon",
];

const VALID_PLACEMENTS: readonly LabelPlacement[] = [
  "front_plaque",
  "bottom_deboss",
];

const VALID_MARKER_STYLES: readonly PeakMarkerStyle[] = [
  "cone",
  "cross",
  "pin",
];

function normMarkerStyle(value: unknown): PeakMarkerStyle {
  return typeof value === "string" &&
    (VALID_MARKER_STYLES as readonly string[]).includes(value)
    ? (value as PeakMarkerStyle)
    : DEFAULT_PEAK_MARKERS_OPTIONS.style;
}

function roundNum(value: unknown, fallback: number): number {
  const num =
    typeof value === "number" && Number.isFinite(value) ? value : fallback;
  return Math.round(num * 1000) / 1000;
}

function normHex(value: unknown, fallback: string): string {
  if (typeof value !== "string") return fallback.toLowerCase();
  const trimmed = value.trim().toLowerCase();
  return /^#[0-9a-f]{6}$/.test(trimmed) ? trimmed : fallback.toLowerCase();
}

function normShape(value: unknown): BaseShape {
  return typeof value === "string" &&
    (VALID_SHAPES as readonly string[]).includes(value)
    ? (value as BaseShape)
    : DEFAULT_INLAY_OPTIONS.shape;
}

function normPlacement(value: unknown): LabelPlacement {
  return typeof value === "string" &&
    (VALID_PLACEMENTS as readonly string[]).includes(value)
    ? (value as LabelPlacement)
    : DEFAULT_LABEL_OPTIONS.placement;
}

export function normalizePresetConfig(
  raw?: Partial<{
    mode: PrintMode;
    inlayOptions: Partial<PresetInlayConfig> & {
      label?: Partial<PresetLabelConfig>;
      peak_markers?: Partial<PresetPeakMarkersConfig>;
    };
    colorOptions: Partial<ColorOptions>;
    palette: Partial<MaterialPalette>;
    baseColor: string;
    insertColor: string;
  }> | null,
): PresetConfig {
  const inl = raw?.inlayOptions;
  const lbl = inl?.label;
  const pm = inl?.peak_markers;
  const col = raw?.colorOptions;
  const pal = raw?.palette;

  const shape = normShape(inl?.shape);
  const forcedSquare = shape === "circle" || shape === "hexagon";
  const mountType = resolveMountType(inl);

  return {
    mode: raw?.mode === "multicolor" ? "multicolor" : "inlay",
    inlayOptions: {
      size_mm: roundNum(inl?.size_mm, DEFAULT_INLAY_OPTIONS.size_mm),
      base_mm: roundNum(inl?.base_mm, DEFAULT_INLAY_OPTIONS.base_mm),
      z_scale: roundNum(inl?.z_scale, DEFAULT_INLAY_OPTIONS.z_scale),
      margin_pct: roundNum(inl?.margin_pct, DEFAULT_INLAY_OPTIONS.margin_pct),
      insert_width_mm: roundNum(
        inl?.insert_width_mm,
        DEFAULT_INLAY_OPTIONS.insert_width_mm,
      ),
      clearance_mm: roundNum(
        inl?.clearance_mm,
        DEFAULT_INLAY_OPTIONS.clearance_mm,
      ),
      protrude_mm: roundNum(
        inl?.protrude_mm,
        DEFAULT_INLAY_OPTIONS.protrude_mm,
      ),
      mount_type: mountType,
      magnet_enabled: isMagnetMount(mountType),
      magnet_diameter_mm: roundNum(
        inl?.magnet_diameter_mm,
        DEFAULT_INLAY_OPTIONS.magnet_diameter_mm,
      ),
      magnet_depth_mm: roundNum(
        inl?.magnet_depth_mm,
        DEFAULT_INLAY_OPTIONS.magnet_depth_mm,
      ),
      shape,
      corner_radius_mm: roundNum(
        inl?.corner_radius_mm,
        DEFAULT_INLAY_OPTIONS.corner_radius_mm,
      ),
      keychain_hole_enabled:
        typeof inl?.keychain_hole_enabled === "boolean"
          ? inl.keychain_hole_enabled
          : DEFAULT_INLAY_OPTIONS.keychain_hole_enabled,
      keychain_hole_diameter_mm: roundNum(
        inl?.keychain_hole_diameter_mm,
        DEFAULT_INLAY_OPTIONS.keychain_hole_diameter_mm,
      ),
      square_crop: forcedSquare
        ? true
        : typeof inl?.square_crop === "boolean"
          ? inl.square_crop
          : DEFAULT_INLAY_OPTIONS.square_crop,
      label: {
        enabled:
          typeof lbl?.enabled === "boolean"
            ? lbl.enabled
            : DEFAULT_LABEL_OPTIONS.enabled,
        placement: normPlacement(lbl?.placement),
        font_size_mm: roundNum(
          lbl?.font_size_mm,
          DEFAULT_LABEL_OPTIONS.font_size_mm,
        ),
        depth_mm: roundNum(lbl?.depth_mm, DEFAULT_LABEL_OPTIONS.depth_mm),
      },
      peak_markers: {
        enabled:
          typeof pm?.enabled === "boolean"
            ? pm.enabled
            : DEFAULT_PEAK_MARKERS_OPTIONS.enabled,
        style: normMarkerStyle(pm?.style),
        height_mm: roundNum(
          pm?.height_mm,
          DEFAULT_PEAK_MARKERS_OPTIONS.height_mm,
        ),
        size_mm: roundNum(pm?.size_mm, DEFAULT_PEAK_MARKERS_OPTIONS.size_mm),
      },
    },
    colorOptions: {
      enable_rock:
        typeof col?.enable_rock === "boolean"
          ? col.enable_rock
          : DEFAULT_COLOR_OPTIONS.enable_rock,
      rock_min_elevation_m: roundNum(
        col?.rock_min_elevation_m,
        DEFAULT_COLOR_OPTIONS.rock_min_elevation_m,
      ),
      rock_min_slope_deg: roundNum(
        col?.rock_min_slope_deg,
        DEFAULT_COLOR_OPTIONS.rock_min_slope_deg,
      ),
      enable_water:
        typeof col?.enable_water === "boolean"
          ? col.enable_water
          : DEFAULT_COLOR_OPTIONS.enable_water,
      water_level_pct: roundNum(
        col?.water_level_pct,
        DEFAULT_COLOR_OPTIONS.water_level_pct,
      ),
      color_depth_mm: roundNum(
        col?.color_depth_mm,
        DEFAULT_COLOR_OPTIONS.color_depth_mm,
      ),
    },
    palette: {
      terrain: normHex(pal?.terrain, DEFAULT_PALETTE.terrain),
      rock: normHex(pal?.rock, DEFAULT_PALETTE.rock),
      water: normHex(pal?.water, DEFAULT_PALETTE.water),
      label: normHex(pal?.label, DEFAULT_PALETTE.label),
    },
    baseColor: normHex(raw?.baseColor, "#e6e1d6"),
    insertColor: normHex(raw?.insertColor, "#ef4444"),
  };
}

/**
 * Extracts only reusable preset parameters from current Studio state,
 * deliberately excluding per-route fields (label text and manual crop framing).
 */
export function extractPresetConfig(input: StudioSnapshotInput): PresetConfig {
  return normalizePresetConfig({
    mode: input.mode,
    inlayOptions: {
      size_mm: input.inlayOptions.size_mm,
      base_mm: input.inlayOptions.base_mm,
      z_scale: input.inlayOptions.z_scale,
      margin_pct: input.inlayOptions.margin_pct,
      insert_width_mm: input.inlayOptions.insert_width_mm,
      clearance_mm: input.inlayOptions.clearance_mm,
      protrude_mm: input.inlayOptions.protrude_mm,
      magnet_enabled: isMagnetMount(resolveMountType(input.inlayOptions)),
      mount_type: resolveMountType(input.inlayOptions),
      magnet_diameter_mm: input.inlayOptions.magnet_diameter_mm,
      magnet_depth_mm: input.inlayOptions.magnet_depth_mm,
      shape: input.inlayOptions.shape,
      corner_radius_mm: input.inlayOptions.corner_radius_mm,
      keychain_hole_enabled: input.inlayOptions.keychain_hole_enabled,
      keychain_hole_diameter_mm: input.inlayOptions.keychain_hole_diameter_mm,
      square_crop: input.inlayOptions.square_crop,
      label: {
        enabled: input.inlayOptions.label.enabled,
        placement: input.inlayOptions.label.placement,
        font_size_mm: input.inlayOptions.label.font_size_mm,
        depth_mm: input.inlayOptions.label.depth_mm,
      },
      peak_markers: {
        enabled: input.inlayOptions.peak_markers.enabled,
        style: input.inlayOptions.peak_markers.style,
        height_mm: input.inlayOptions.peak_markers.height_mm,
        size_mm: input.inlayOptions.peak_markers.size_mm,
      },
    },
    colorOptions: { ...input.colorOptions },
    palette: { ...input.palette },
    baseColor: input.baseColor,
    insertColor: input.insertColor,
  });
}

/**
 * Applies a preset config onto the current Studio state while preserving
 * route-specific label text (title/subtitle), selected peaks, and manual crop (rotation/offsets).
 */
export function mergePresetIntoStudio(
  currentInlay: InlayOptions,
  presetConfig: Partial<PresetConfig> | null | undefined,
): StudioSnapshotInput {
  const norm = normalizePresetConfig(presetConfig);
  return {
    mode: norm.mode,
    inlayOptions: {
      ...norm.inlayOptions,
      rotation_deg: currentInlay.rotation_deg,
      offset_x_pct: currentInlay.offset_x_pct,
      offset_y_pct: currentInlay.offset_y_pct,
      label: {
        ...norm.inlayOptions.label,
        title: currentInlay.label.title,
        subtitle: currentInlay.label.subtitle,
      },
      peak_markers: {
        ...norm.inlayOptions.peak_markers,
        points_local_m: currentInlay.peak_markers.points_local_m.map(
          ([x, y]) => [x, y] as [number, number],
        ),
        points_geo: currentInlay.peak_markers.points_geo.map((p) => ({ ...p })),
      },
    },
    colorOptions: { ...norm.colorOptions },
    palette: { ...norm.palette },
    baseColor: norm.baseColor,
    insertColor: norm.insertColor,
  };
}

export function arePresetConfigsEqual(
  a: PresetConfig,
  b: PresetConfig,
): boolean {
  const na = normalizePresetConfig(a);
  const nb = normalizePresetConfig(b);
  return JSON.stringify(na) === JSON.stringify(nb);
}
