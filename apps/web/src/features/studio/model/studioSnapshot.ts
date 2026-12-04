import { cloneInlaySnapshot } from "./labelsAndMarkers";
import {
  DEFAULT_COLOR_OPTIONS,
  DEFAULT_INLAY_OPTIONS,
  DEFAULT_LABEL_OPTIONS,
  DEFAULT_PALETTE,
  DEFAULT_PEAK_MARKERS_OPTIONS,
  isMagnetMount,
  resolveMountType,
  type ColorOptions,
  type DemSourceMode,
  type InlayOptions,
  type MaterialPalette,
  type PrintMode,
  type StudioConfig,
} from "./studioTypes";

export interface NormalizedStudioState {
  mode: PrintMode;
  inlayOptions: InlayOptions;
  colorOptions: ColorOptions;
  palette: MaterialPalette;
  baseColor: string;
  insertColor: string;
  activePresetId: string | null;
  demSource: DemSourceMode;
}

export function buildStudioConfigSnapshot(
  state: NormalizedStudioState,
): StudioConfig {
  return {
    mode: state.mode,
    inlayOptions: cloneInlaySnapshot(state.inlayOptions, [], false),
    colorOptions: {
      enable_rock: state.colorOptions.enable_rock,
      rock_min_elevation_m: state.colorOptions.rock_min_elevation_m,
      rock_min_slope_deg: state.colorOptions.rock_min_slope_deg,
      enable_water: state.colorOptions.enable_water,
      water_level_pct: state.colorOptions.water_level_pct,
      color_depth_mm: state.colorOptions.color_depth_mm,
    },
    palette: {
      terrain: state.palette.terrain,
      rock: state.palette.rock,
      water: state.palette.water,
      label: state.palette.label,
    },
    baseColor: state.baseColor,
    insertColor: state.insertColor,
    activePresetId: state.activePresetId,
    demSource: state.demSource,
  };
}

export function normalizeSavedStudioConfig(
  saved: StudioConfig,
): NormalizedStudioState {
  const rawInlay = saved.inlayOptions ?? {};
  const mountType = resolveMountType(rawInlay);
  return {
    mode: saved.mode === "multicolor" ? "multicolor" : "inlay",
    inlayOptions: {
      ...DEFAULT_INLAY_OPTIONS,
      ...rawInlay,
      mount_type: mountType,
      magnet_enabled: isMagnetMount(mountType),
      label: {
        ...DEFAULT_LABEL_OPTIONS,
        ...(rawInlay.label ?? {}),
      },
      peak_markers: {
        ...DEFAULT_PEAK_MARKERS_OPTIONS,
        ...(rawInlay.peak_markers ?? {}),
        points_local_m: [],
        points_geo: (rawInlay.peak_markers?.points_geo ?? []).map((p) => ({
          ...p,
        })),
      },
    },
    colorOptions: {
      ...DEFAULT_COLOR_OPTIONS,
      ...(saved.colorOptions ?? {}),
    },
    palette: { ...DEFAULT_PALETTE, ...(saved.palette ?? {}) },
    baseColor: saved.baseColor ?? "#e6e1d6",
    insertColor: saved.insertColor ?? "#ef4444",
    activePresetId: saved.activePresetId ?? null,
    demSource: saved.demSource === "terrarium" ? "terrarium" : "auto",
  };
}
