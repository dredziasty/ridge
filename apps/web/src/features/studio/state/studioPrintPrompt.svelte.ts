import { routeState } from "@/features/routes/state/routes.svelte";
import type { ModelBoundsMm } from "../engine/scene";
import type { PrintMode, StudioConfig } from "../model/studioTypes";

export interface PrintPromptData {
  label: string;
  mode: PrintMode;
  presetName: string | null;
  dimensionsMm: string;
  studioConfig: StudioConfig;
  saved: boolean;
}

/**
 * Manages the transient post-export prompt offering to log the exported model
 * into the active route's print history.
 */
export class StudioPrintPromptState {
  prompt = $state<PrintPromptData | null>(null);
  isLogging = $state(false);
  private timer: ReturnType<typeof setTimeout> | null = null;

  show(params: {
    exportMode: PrintMode;
    modelBounds: ModelBoundsMm;
    presetName: string | null;
    sizeMm: number;
    studioConfig: StudioConfig;
  }) {
    this.clearTimer();
    const dims = `${Math.round(params.modelBounds.widthMm)}×${Math.round(params.modelBounds.depthMm)}×${Math.round(params.modelBounds.heightMm)} mm`;
    const modeTag = params.exportMode === "multicolor" ? "3MF" : "STL";
    const label = params.presetName
      ? `${params.presetName} · ${dims} (${modeTag})`
      : `Magnes ${Math.round(params.sizeMm)} mm (${modeTag})`;

    this.prompt = {
      label,
      mode: params.exportMode,
      presetName: params.presetName,
      dimensionsMm: dims,
      studioConfig: params.studioConfig,
      saved: false,
    };
    this.timer = setTimeout(() => {
      this.prompt = null;
      this.timer = null;
    }, 14_000);
  }

  async confirmLog(
    routeId: string | null,
    onError: (msg: string) => void,
  ): Promise<void> {
    if (!routeId || !this.prompt || this.isLogging || this.prompt.saved) return;
    this.isLogging = true;
    try {
      await routeState.logRoutePrint(routeId, {
        label: this.prompt.label,
        mode: this.prompt.mode,
        preset_name: this.prompt.presetName,
        dimensions_mm: this.prompt.dimensionsMm,
        studio_config: this.prompt.studioConfig,
        clear_planned: true,
      });
      this.prompt = { ...this.prompt, saved: true };
      this.clearTimer();
      this.timer = setTimeout(() => {
        this.prompt = null;
        this.timer = null;
      }, 3000);
    } catch (err) {
      onError(
        err instanceof Error
          ? err.message
          : "Nie udało się zapisać wpisu w dzienniku wydruków",
      );
    } finally {
      this.isLogging = false;
    }
  }

  dismiss() {
    this.clearTimer();
    this.prompt = null;
  }

  private clearTimer() {
    if (this.timer !== null) {
      clearTimeout(this.timer);
      this.timer = null;
    }
  }

  dispose() {
    this.clearTimer();
  }
}
