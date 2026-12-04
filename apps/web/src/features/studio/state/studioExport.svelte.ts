import { triggerDownload } from "@/shared/api/download";
import { saveRouteStudioConfig } from "@/features/routes/api/routesApi";
import { routeState } from "@/features/routes/state/routes.svelte";
import {
  exportSavedRoute3mf,
  exportSavedRouteBundle,
  exportSavedRouteInlayPart,
  exportToleranceTestStl,
  fetchRouteDem,
  fetchRoutePlaces,
} from "../api/studioApi";
import { generateToleranceTestStlWasm, setWorkerDem } from "../engine/wasm";
import type {
  ColorOptions,
  DemCropQuery,
  DemSourceMode,
  InlayOptions,
  MaterialPalette,
  RouteDemData,
  RoutePlacesResponse,
  StudioConfig,
} from "../model/studioTypes";

export interface StudioTerrainLoadResult {
  dem: RouteDemData;
  places: RoutePlacesResponse | null;
}

class StudioExportState {
  isExporting = $state(false);
  error = $state<string | null>(null);

  reset() {
    this.isExporting = false;
    this.error = null;
  }

  private async runExport(
    task: () => Promise<{ blob: Blob; filename: string }>,
    fallbackError: string,
  ): Promise<boolean> {
    if (!routeState.activeRouteId || this.isExporting) return false;

    this.isExporting = true;
    this.error = null;
    try {
      const { blob, filename } = await task();
      triggerDownload(blob, filename);
      return true;
    } catch (err) {
      console.error(fallbackError, err);
      this.error = err instanceof Error ? err.message : fallbackError;
      return false;
    } finally {
      this.isExporting = false;
    }
  }

  async exportActiveRoute3mf(
    options: InlayOptions,
    colors: ColorOptions,
    palette: MaterialPalette,
    demSource?: DemSourceMode,
  ): Promise<boolean> {
    const id = routeState.activeRouteId;
    if (!id) return false;
    return this.runExport(
      () => exportSavedRoute3mf(id, options, colors, palette, demSource),
      "Nie udało się wygenerować 3MF",
    );
  }

  async exportActiveRouteInlayPart(
    part: "base" | "insert",
    options: InlayOptions,
    demSource?: DemSourceMode,
  ): Promise<boolean> {
    const id = routeState.activeRouteId;
    if (!id) return false;
    return this.runExport(
      () => exportSavedRouteInlayPart(id, part, options, demSource),
      "Nie udało się wygenerować STL",
    );
  }

  async exportActiveRouteBundle(
    multicolor: boolean,
    options: InlayOptions,
    colors: ColorOptions,
    palette: MaterialPalette,
    demSource?: DemSourceMode,
  ): Promise<boolean> {
    const id = routeState.activeRouteId;
    if (!id) return false;
    return this.runExport(
      () =>
        exportSavedRouteBundle(
          id,
          multicolor,
          options,
          colors,
          palette,
          demSource,
        ),
      "Nie udało się wygenerować paczki ZIP",
    );
  }

  async saveStudioConfig(
    id: string,
    config: StudioConfig,
    signal?: AbortSignal,
  ): Promise<void> {
    await saveRouteStudioConfig(id, config, signal);
    if (routeState.activeRouteId === id) {
      routeState.activeStudioConfig = config;
    }
  }

  async loadTerrainBundle(
    routeId: string,
    crop: DemCropQuery,
    demSource: DemSourceMode,
    signal: AbortSignal,
  ): Promise<StudioTerrainLoadResult> {
    const placesPromise = fetchRoutePlaces(routeId, crop, 15, signal).catch(
      () => null,
    );
    const dem = await fetchRouteDem(routeId, crop, 220, signal, demSource);
    if (!signal.aborted) {
      setWorkerDem(dem);
    }
    const places = await placesPromise;
    return { dem, places };
  }

  async downloadToleranceTest(options: InlayOptions): Promise<void> {
    try {
      const bytes = await generateToleranceTestStlWasm(options);
      const copy = new Uint8Array(new ArrayBuffer(bytes.byteLength));
      copy.set(bytes);
      const blob = new Blob([copy], { type: "model/stl" });
      triggerDownload(blob, "ridge-test-pasowania-25x25.stl");
    } catch {
      const { blob, filename } = await exportToleranceTestStl(options);
      triggerDownload(blob, filename);
    }
  }
}

export const studioExportState = new StudioExportState();
