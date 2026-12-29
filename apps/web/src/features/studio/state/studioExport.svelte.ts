import { triggerDownload } from "@/shared/api/download";
import { authState } from "@/features/auth/state/auth.svelte";
import { isShowcaseRouteId } from "@/features/demo/model/demoTypes";
import { demoStore } from "@/features/demo/state/demoStore.svelte";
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
import { attachProjectedPeakMarkers } from "../engine/cropFootprint";
import {
  exportInlay3mfWasm,
  exportInlayBundleZipWasm,
  exportInlayPartStlWasm,
  generateToleranceTestStlWasm,
  setWorkerDem,
} from "../engine/wasm";
import {
  buildCropFromInlayOptions,
  buildDemCacheKey,
  buildExportFilename,
  computeExportMaxGrid,
  exportMimeType,
  isDemSufficientForExport,
  type StudioExportKind,
} from "../model/exportMeta";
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

const PREVIEW_DEM_MAX_GRID = 220;

export interface StudioTerrainLoadResult {
  dem: RouteDemData;
  places: RoutePlacesResponse | null;
}

interface CachedDemEntry {
  key: string;
  maxGrid: number;
  dem: RouteDemData;
}

function bytesToBlob(bytes: Uint8Array, mimeType: string): Blob {
  if (bytes.buffer instanceof ArrayBuffer) {
    return new Blob([bytes as Uint8Array<ArrayBuffer>], { type: mimeType });
  }
  const copy = new Uint8Array(new ArrayBuffer(bytes.byteLength));
  copy.set(bytes);
  return new Blob([copy], { type: mimeType });
}

class StudioExportState {
  isExporting = $state(false);
  error = $state<string | null>(null);

  private cachedDem: CachedDemEntry | null = null;

  reset() {
    this.isExporting = false;
    this.error = null;
    this.cachedDem = null;
  }

  private getActiveRouteName(): string {
    return routeState.activeRouteName?.trim() || "Trasa Ridge";
  }

  private async resolveExportDem(
    routeId: string,
    crop: DemCropQuery,
    sizeMm: number,
    demSource?: DemSourceMode,
  ): Promise<RouteDemData> {
    const key = buildDemCacheKey(routeId, crop, demSource ?? "auto");
    const rawGrid = computeExportMaxGrid(sizeMm);
    const maxGrid =
      demoStore.isDemoActive && !isShowcaseRouteId(routeId)
        ? Math.min(rawGrid, demoStore.bounds.maxTerrainGrid)
        : rawGrid;

    if (
      this.cachedDem?.key === key &&
      this.cachedDem.maxGrid >= maxGrid &&
      isDemSufficientForExport(this.cachedDem.dem, maxGrid)
    ) {
      return this.cachedDem.dem;
    }

    const dem = demoStore.isDemoActive
      ? (await demoStore.loadStudioTerrain(routeId, routeState.routeCoords, crop, maxGrid)).dem
      : await fetchRouteDem(routeId, crop, maxGrid, undefined, demSource);
    this.cachedDem = { key, maxGrid, dem };
    return dem;
  }

  private async runExportWithFallback(
    kind: StudioExportKind,
    routeName: string,
    clientTask: () => Promise<Uint8Array<ArrayBuffer>>,
    serverFallback: () => Promise<{ blob: Blob; filename: string }>,
    fallbackError: string,
  ): Promise<boolean> {
    if (!routeState.activeRouteId || this.isExporting) return false;

    this.isExporting = true;
    this.error = null;
    try {
      let result: { blob: Blob; filename: string };
      try {
        const bytes = await clientTask();
        result = {
          blob: bytesToBlob(bytes, exportMimeType(kind)),
          filename: buildExportFilename(kind, routeName),
        };
      } catch (clientErr) {
        if (authState.status !== "authenticated") {
          throw clientErr;
        }
        console.warn(
          `Client WASM export (${kind}) failed; falling back to server:`,
          clientErr,
        );
        result = await serverFallback();
      }
      triggerDownload(result.blob, result.filename);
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
    const crop = buildCropFromInlayOptions(options);
    const localOptions = attachProjectedPeakMarkers(
      options,
      routeState.routeCoords,
      crop,
    );
    const routeName = this.getActiveRouteName();

    return this.runExportWithFallback(
      "base-3mf",
      routeName,
      async () => {
        const dem = await this.resolveExportDem(
          id,
          crop,
          options.size_mm,
          demSource,
        );
        return exportInlay3mfWasm(routeName, localOptions, colors, palette, dem);
      },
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
    const crop = buildCropFromInlayOptions(options);
    const localOptions = attachProjectedPeakMarkers(
      options,
      routeState.routeCoords,
      crop,
    );
    const kind: StudioExportKind = part === "base" ? "base-stl" : "insert-stl";
    const routeName = this.getActiveRouteName();

    return this.runExportWithFallback(
      kind,
      routeName,
      async () => {
        const dem = await this.resolveExportDem(
          id,
          crop,
          options.size_mm,
          demSource,
        );
        return exportInlayPartStlWasm(part, localOptions, dem);
      },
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
    const crop = buildCropFromInlayOptions(options);
    const localOptions = attachProjectedPeakMarkers(
      options,
      routeState.routeCoords,
      crop,
    );
    const routeName = this.getActiveRouteName();

    return this.runExportWithFallback(
      "bundle-zip",
      routeName,
      async () => {
        const dem = await this.resolveExportDem(
          id,
          crop,
          options.size_mm,
          demSource,
        );
        return exportInlayBundleZipWasm(
          routeName,
          multicolor,
          localOptions,
          colors,
          palette,
          dem,
        );
      },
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
    if (demoStore.isDemoActive) {
      demoStore.saveLocalStudioConfig(id, config);
    } else {
      await saveRouteStudioConfig(id, config, signal);
    }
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
    if (demoStore.isDemoActive) {
      const { dem, places } = await demoStore.loadStudioTerrain(
        routeId,
        routeState.routeCoords,
        crop,
        PREVIEW_DEM_MAX_GRID,
        signal,
      );
      if (!signal.aborted) {
        this.cachedDem = {
          key: buildDemCacheKey(routeId, crop, demSource),
          maxGrid: Math.max(dem.cols, dem.rows),
          dem,
        };
        setWorkerDem(dem);
      }
      return { dem, places };
    }

    const placesPromise = fetchRoutePlaces(routeId, crop, 15, signal).catch(
      () => null,
    );
    const dem = await fetchRouteDem(
      routeId,
      crop,
      PREVIEW_DEM_MAX_GRID,
      signal,
      demSource,
    );
    if (!signal.aborted) {
      this.cachedDem = {
        key: buildDemCacheKey(routeId, crop, demSource),
        maxGrid: PREVIEW_DEM_MAX_GRID,
        dem,
      };
      setWorkerDem(dem);
    }
    const places = await placesPromise;
    return { dem, places };
  }

  async downloadToleranceTest(options: InlayOptions): Promise<void> {
    try {
      const bytes = await generateToleranceTestStlWasm(options);
      const blob = bytesToBlob(bytes, exportMimeType("tolerance-test"));
      triggerDownload(blob, buildExportFilename("tolerance-test"));
    } catch (err) {
      if (authState.status !== "authenticated") throw err;
      const { blob, filename } = await exportToleranceTestStl(options);
      triggerDownload(blob, filename);
    }
  }
}

export const studioExportState = new StudioExportState();
