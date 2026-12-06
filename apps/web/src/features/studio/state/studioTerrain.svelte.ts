import { untrack } from "svelte";
import type {
  DemCropQuery,
  DemSourceMode,
  RouteDemData,
  RoutePlace,
} from "../model/studioTypes";
import { studioExportState } from "./studioExport.svelte";

/**
 * Manages debounced DEM + nearby places fetching for the active route crop.
 */
export class StudioTerrainState {
  demData = $state<RouteDemData | null>(null);
  routePlaces = $state<RoutePlace[]>([]);
  placesIndexed = $state(true);
  isLoadingDem = $state(false);
  error = $state<string | null>(null);
  revision = $state(0);

  private lastRouteId: string | null = null;
  private lastCropKey: string | null = null;

  invalidate() {
    this.lastCropKey = null;
    this.revision += 1;
  }

  scheduleFetch(
    routeId: string | null,
    crop: DemCropQuery,
    demSource: DemSourceMode,
    onRouteChanged: () => void,
  ): () => void {
    if (!routeId) return () => {};

    const cropKey = `${crop.marginPct}|${crop.rotationDeg}|${crop.offsetXPct}|${crop.offsetYPct}|${crop.squareCrop}|${demSource}|${this.revision}`;
    const isRouteChanged = routeId !== this.lastRouteId;
    const hasDem = untrack(() => this.demData !== null);

    if (isRouteChanged) {
      this.demData = null;
      this.routePlaces = [];
      onRouteChanged();
    }
    if (!isRouteChanged && this.lastCropKey === cropKey && hasDem) {
      return () => {};
    }

    const controller = new AbortController();
    const timer = setTimeout(async () => {
      this.isLoadingDem = true;
      this.error = null;
      try {
        const { dem: fetched, places: placesResp } =
          await studioExportState.loadTerrainBundle(
            routeId,
            crop,
            demSource,
            controller.signal,
          );
        if (controller.signal.aborted) return;
        this.demData = fetched;
        this.lastRouteId = routeId;
        this.lastCropKey = cropKey;
        if (placesResp) {
          this.routePlaces = placesResp.items;
          this.placesIndexed = placesResp.indexed;
        }
      } catch (err) {
        if (!controller.signal.aborted) {
          this.error =
            err instanceof Error
              ? err.message
              : "Nie udało się pobrać danych terenu";
        }
      } finally {
        if (!controller.signal.aborted) {
          this.isLoadingDem = false;
        }
      }
    }, isRouteChanged || !hasDem ? 0 : 250);

    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }
}
