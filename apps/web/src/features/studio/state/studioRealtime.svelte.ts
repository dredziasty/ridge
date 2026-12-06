import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import { navigateTo } from "@/shared/navigation";
import type { StudioConfigState } from "./studioConfig.svelte";
import { studioExportState } from "./studioExport.svelte";
import type { StudioTerrainState } from "./studioTerrain.svelte";

export interface StudioRealtimeDeps {
  getRouteId: () => string | null;
  cfg: StudioConfigState;
  terrain: StudioTerrainState;
}

export class StudioRealtimeState {
  isExiting = $state(false);

  private readonly deps: StudioRealtimeDeps;

  constructor(deps: StudioRealtimeDeps) {
    this.deps = deps;
  }

  bind(): () => void {
    return subscribeRealtime((frame) => this.handleFrame(frame));
  }

  scheduleAutosave(routeId: string | null): () => void {
    const { cfg } = this.deps;
    if (!routeId || cfg.hydratedRouteId !== routeId || this.isExiting) {
      return () => {};
    }
    const snap = cfg.snapshotStudioConfig();
    const serialized = JSON.stringify(snap);
    if (serialized === cfg.lastSavedJson) return () => {};

    const controller = new AbortController();
    cfg.saveStatus = "saving";
    const timer = setTimeout(async () => {
      try {
        await studioExportState.saveStudioConfig(routeId, snap, controller.signal);
        if (!controller.signal.aborted) {
          cfg.lastSavedJson = serialized;
          cfg.saveStatus = "saved";
        }
      } catch {
        if (!controller.signal.aborted) cfg.saveStatus = "idle";
      }
    }, 800);

    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }

  private handleFrame(frame: RealtimeFrame) {
    const routeId = this.deps.getRouteId();
    if (!routeId) return;

    if (frame.type === "route_removed" && frame.route_id === routeId) {
      this.isExiting = true;
      void navigateTo("/");
      return;
    }

    if (
      frame.type === "route_changed" &&
      frame.route_id === routeId &&
      (frame.kind === "geometry" || frame.kind === "elevation")
    ) {
      this.deps.terrain.invalidate();
    }
  }
}
