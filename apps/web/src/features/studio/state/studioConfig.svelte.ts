import {
  buildRouteSubtitle,
  cloneDefaultInlay,
  cloneInlaySnapshot,
  togglePeakMarkerList,
  type RouteSummaryInfo,
} from "../model/labelsAndMarkers";
import {
  arePresetConfigsEqual,
  extractPresetConfig,
  mergePresetIntoStudio,
  type StudioPreset,
} from "../model/presetConfig";
import {
  buildStudioConfigSnapshot,
  normalizeSavedStudioConfig,
} from "../model/studioSnapshot";
import {
  computeOptimalRotationDeg,
  DEFAULT_COLOR_OPTIONS,
  DEFAULT_PALETTE,
  type ColorOptions,
  type DemSourceMode,
  type InlayOptions,
  type MaterialPalette,
  type PrintMode,
  type RoutePlace,
  type StudioConfig,
} from "../model/studioTypes";
import { StudioHistory } from "./history.svelte";
import { presetState } from "./presets.svelte";

/**
 * Reactive configuration, preset synchronization, undo/redo history, and
 * auto-save tracking for the 3D STL Studio workspace.
 */
export class StudioConfigState {
  mode = $state<PrintMode>("inlay");
  inlayOptions = $state<InlayOptions>(cloneDefaultInlay());
  colorOptions = $state<ColorOptions>({ ...DEFAULT_COLOR_OPTIONS });
  palette = $state<MaterialPalette>({ ...DEFAULT_PALETTE });

  baseColor = $state("#e6e1d6");
  insertColor = $state("#ef4444");
  activePresetId = $state<string | null>(null);
  demSource = $state<DemSourceMode>("auto");

  explodeMm = $state(0);
  showBase = $state(true);
  showInsert = $state(true);
  wireframe = $state(false);

  saveStatus = $state<"idle" | "saving" | "saved">("idle");
  hydratedRouteId = $state<string | null>(null);
  lastSavedJson = "";

  readonly history = new StudioHistory();
  private suppressHistoryJson: string | null = null;
  private historyTimer: ReturnType<typeof setTimeout> | null = null;

  activePreset = $derived(presetState.getById(this.activePresetId));

  currentPresetConfig = $derived(
    extractPresetConfig({
      mode: this.mode,
      inlayOptions: this.inlayOptions,
      colorOptions: this.colorOptions,
      palette: this.palette,
      baseColor: this.baseColor,
      insertColor: this.insertColor,
    }),
  );

  isPresetDirty = $derived(
    this.activePreset
      ? !arePresetConfigsEqual(
          this.currentPresetConfig,
          this.activePreset.config,
        )
      : false,
  );

  cloneInlay(
    routePlaces: RoutePlace[],
    includeLocalMarkers = true,
  ): InlayOptions {
    return cloneInlaySnapshot(
      this.inlayOptions,
      routePlaces,
      includeLocalMarkers,
    );
  }

  snapshotStudioConfig(): StudioConfig {
    return buildStudioConfigSnapshot({
      mode: this.mode,
      inlayOptions: this.inlayOptions,
      colorOptions: this.colorOptions,
      palette: this.palette,
      baseColor: this.baseColor,
      insertColor: this.insertColor,
      activePresetId: this.activePresetId,
      demSource: this.demSource,
    });
  }

  applyStudioSnapshot(saved: StudioConfig) {
    const next = normalizeSavedStudioConfig(saved);
    this.mode = next.mode;
    this.inlayOptions = next.inlayOptions;
    this.colorOptions = next.colorOptions;
    this.palette = next.palette;
    this.baseColor = next.baseColor;
    this.insertColor = next.insertColor;
    this.activePresetId = next.activePresetId;
    this.demSource = next.demSource;
  }

  hydrateForRoute(
    routeId: string,
    saved: StudioConfig | null,
    routeInfo: RouteSummaryInfo,
  ): boolean {
    if (saved) {
      this.applyStudioSnapshot(saved);
    } else {
      if (!presetState.loaded) return false;
      this.applyDefaultsOrDefaultPreset(routeInfo, false);
    }

    const initialSnap = this.snapshotStudioConfig();
    this.lastSavedJson = JSON.stringify(initialSnap);
    this.suppressHistoryJson = this.lastSavedJson;
    this.history.reset(initialSnap);
    this.hydratedRouteId = routeId;
    this.saveStatus = "idle";
    return true;
  }

  scheduleHistoryCommit(
    routeId: string | null,
    isDraggingSlider: boolean,
  ): () => void {
    if (!routeId || this.hydratedRouteId !== routeId) return () => {};
    const snap = this.snapshotStudioConfig();
    const serialized = JSON.stringify(snap);

    if (
      this.suppressHistoryJson !== null &&
      serialized === this.suppressHistoryJson
    ) {
      this.suppressHistoryJson = null;
      return () => {};
    }
    if (isDraggingSlider) return () => {};

    this.clearHistoryTimer();
    this.historyTimer = setTimeout(() => {
      this.historyTimer = null;
      this.history.commit(snap);
    }, 350);

    return () => this.clearHistoryTimer();
  }

  commitHistoryNow(routeId: string | null) {
    if (this.hydratedRouteId !== routeId) return;
    this.clearHistoryTimer();
    this.history.commit(this.snapshotStudioConfig());
  }

  performUndo() {
    if (this.historyTimer !== null) {
      this.clearHistoryTimer();
      this.history.commit(this.snapshotStudioConfig());
    }
    const prev = this.history.undo();
    if (!prev) return;
    this.suppressHistoryJson = JSON.stringify(prev);
    this.applyStudioSnapshot(prev);
  }

  performRedo() {
    this.clearHistoryTimer();
    const next = this.history.redo();
    if (!next) return;
    this.suppressHistoryJson = JSON.stringify(next);
    this.applyStudioSnapshot(next);
  }

  fillEmptyLabelFromRoute(routeInfo: RouteSummaryInfo) {
    const subtitle = buildRouteSubtitle(routeInfo);
    if (this.inlayOptions.label.title.trim() === "") {
      this.inlayOptions.label.title = routeInfo.name ?? "Trasa Ridge";
    }
    if (this.inlayOptions.label.subtitle.trim() === "") {
      this.inlayOptions.label.subtitle = subtitle;
    }
  }

  fillLabelFromRoute(routeInfo: RouteSummaryInfo) {
    this.inlayOptions.label.enabled = true;
    this.inlayOptions.label.title = routeInfo.name ?? "Trasa Ridge";
    this.inlayOptions.label.subtitle = buildRouteSubtitle(routeInfo);
  }

  applyPlaceLabel(place: RoutePlace, routeInfo: RouteSummaryInfo) {
    this.inlayOptions.label.enabled = true;
    this.inlayOptions.label.title =
      place.elevation_m !== null
        ? `${place.name} · ${place.elevation_m} m`
        : place.name;
    if (this.inlayOptions.label.subtitle.trim() === "") {
      this.inlayOptions.label.subtitle = buildRouteSubtitle(routeInfo);
    }
  }

  togglePeakMarker(place: RoutePlace) {
    this.inlayOptions.peak_markers.points_geo = togglePeakMarkerList(
      this.inlayOptions.peak_markers.points_geo,
      place,
    );
  }

  autoRotateCrop(coords: [number, number][]) {
    if (coords.length < 2) return;
    this.inlayOptions.rotation_deg = computeOptimalRotationDeg(coords);
  }

  resetOptions(routeInfo: RouteSummaryInfo) {
    this.applyDefaultsOrDefaultPreset(routeInfo, true);
  }

  applyPreset(
    preset: StudioPreset,
    routePlaces: RoutePlace[],
    routeInfo: RouteSummaryInfo,
  ) {
    const merged = mergePresetIntoStudio(
      this.cloneInlay(routePlaces),
      preset.config,
    );
    this.mode = merged.mode;
    this.inlayOptions = merged.inlayOptions;
    this.colorOptions = merged.colorOptions;
    this.palette = merged.palette;
    this.baseColor = merged.baseColor;
    this.insertColor = merged.insertColor;
    this.activePresetId = preset.id;

    if (this.inlayOptions.label.enabled) {
      this.fillEmptyLabelFromRoute(routeInfo);
    }
  }

  async createPreset(payload: {
    name: string;
    description: string;
    is_default: boolean;
  }) {
    const created = await presetState.createPreset({
      ...payload,
      config: this.currentPresetConfig,
    });
    this.activePresetId = created.id;
  }

  async overwritePreset(id: string) {
    await presetState.overwritePreset(id, this.currentPresetConfig);
    this.activePresetId = id;
  }

  async updatePresetMeta(
    id: string,
    meta: { name?: string; description?: string; is_default?: boolean },
  ) {
    await presetState.updatePresetMeta(id, meta);
  }

  async deletePreset(id: string) {
    await presetState.removePreset(id);
    if (this.activePresetId === id) {
      this.activePresetId = null;
    }
  }

  private applyDefaultsOrDefaultPreset(
    routeInfo: RouteSummaryInfo,
    resetViewportToggles: boolean,
  ) {
    const def = presetState.defaultPreset;
    if (def) {
      const merged = mergePresetIntoStudio(cloneDefaultInlay(), def.config);
      this.mode = merged.mode;
      this.inlayOptions = merged.inlayOptions;
      this.colorOptions = merged.colorOptions;
      this.palette = merged.palette;
      this.baseColor = merged.baseColor;
      this.insertColor = merged.insertColor;
      this.activePresetId = def.id;
      if (this.inlayOptions.label.enabled) {
        this.fillEmptyLabelFromRoute(routeInfo);
      }
    } else {
      this.mode = "inlay";
      this.inlayOptions = cloneDefaultInlay();
      this.colorOptions = { ...DEFAULT_COLOR_OPTIONS };
      this.palette = { ...DEFAULT_PALETTE };
      this.baseColor = "#e6e1d6";
      this.insertColor = "#ef4444";
      this.activePresetId = null;
      this.demSource = "auto";
    }
    if (resetViewportToggles) {
      this.explodeMm = 0;
      this.showBase = true;
      this.showInsert = true;
      this.demSource = "auto";
    }
  }

  private clearHistoryTimer() {
    if (this.historyTimer !== null) {
      clearTimeout(this.historyTimer);
      this.historyTimer = null;
    }
  }

  dispose() {
    this.clearHistoryTimer();
  }
}
