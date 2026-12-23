import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import { DEMO_SYSTEM_PRESETS } from "@/features/demo/model/demoPresets";
import { demoStore } from "@/features/demo/state/demoStore.svelte";
import {
  createStudioPreset,
  deleteStudioPreset,
  listStudioPresets,
  updateStudioPreset,
} from "../api/presetsApi";
import type {
  CreatePresetPayload,
  PresetConfig,
  StudioPreset,
} from "../model/presetConfig";

function sortPresets(items: StudioPreset[]): StudioPreset[] {
  return [...items].sort((a, b) => {
    if (a.is_system !== b.is_system) return a.is_system ? 1 : -1;
    if (a.is_default !== b.is_default) return a.is_default ? -1 : 1;
    const cmpDate = b.updated_at.localeCompare(a.updated_at);
    if (cmpDate !== 0) return cmpDate;
    return a.name.localeCompare(b.name, "pl");
  });
}

class PresetState {
  presets = $state<StudioPreset[]>([]);
  loaded = $state(false);
  isLoading = $state(false);
  isSaving = $state(false);
  error = $state<string | null>(null);

  private inflightLoad: Promise<void> | null = null;
  private refreshTimer: ReturnType<typeof setTimeout> | null = null;

  constructor() {
    subscribeRealtime((frame) => this.handleRealtimeFrame(frame));
  }

  private handleRealtimeFrame(frame: RealtimeFrame) {
    if (!this.loaded) return;
    if (frame.type === "presets_changed") {
      if (this.refreshTimer !== null) clearTimeout(this.refreshTimer);
      this.refreshTimer = setTimeout(() => {
        this.refreshTimer = null;
        void this.loadPresets(true, true);
      }, 250);
      return;
    }
    if (frame.type === "reconnected" || frame.type === "resync") {
      if (this.refreshTimer !== null) {
        clearTimeout(this.refreshTimer);
        this.refreshTimer = null;
      }
      void this.loadPresets(true, true);
    }
  }

  defaultPreset = $derived(
    this.presets.find((p) => !p.is_system && p.is_default) ??
      this.presets.find((p) => p.is_system && p.is_default) ??
      null,
  );

  reset() {
    if (this.refreshTimer !== null) {
      clearTimeout(this.refreshTimer);
      this.refreshTimer = null;
    }
    this.presets = [];
    this.loaded = false;
    this.isLoading = false;
    this.isSaving = false;
    this.error = null;
    this.inflightLoad = null;
  }

  getById(id: string | null | undefined): StudioPreset | null {
    if (!id) return null;
    return this.presets.find((p) => p.id === id) ?? null;
  }

  async loadPresets(force = false, silent = false): Promise<void> {
    if (demoStore.isDemoActive) {
      this.presets = [...DEMO_SYSTEM_PRESETS];
      this.loaded = true;
      this.isLoading = false;
      this.error = null;
      return;
    }
    if (this.loaded && !force) return;
    if (this.inflightLoad && !force) return this.inflightLoad;

    if (!silent) {
      this.isLoading = true;
      this.error = null;
    }

    const task = (async () => {
      try {
        const list = await listStudioPresets();
        this.presets = sortPresets(list);
      } catch (err) {
        if (!silent) {
          this.error =
            err instanceof Error
              ? err.message
              : "Nie udało się pobrać presetów";
        }
      } finally {
        this.loaded = true;
        if (!silent) this.isLoading = false;
        this.inflightLoad = null;
      }
    })();

    this.inflightLoad = task;
    return task;
  }

  async createPreset(payload: CreatePresetPayload): Promise<StudioPreset> {
    this.isSaving = true;
    this.error = null;
    try {
      const created = await createStudioPreset(payload);
      const next = created.is_default
        ? this.presets.map((p) =>
            p.is_default && p.is_system === created.is_system
              ? { ...p, is_default: false }
              : p,
          )
        : this.presets;
      this.presets = sortPresets([created, ...next]);
      return created;
    } catch (err) {
      this.error =
        err instanceof Error ? err.message : "Nie udało się zapisać presetu";
      throw err;
    } finally {
      this.isSaving = false;
    }
  }

  async overwritePreset(id: string, config: PresetConfig): Promise<StudioPreset> {
    this.isSaving = true;
    this.error = null;
    try {
      const updated = await updateStudioPreset(id, { config });
      this.presets = sortPresets(
        this.presets.map((p) => (p.id === id ? updated : p)),
      );
      return updated;
    } catch (err) {
      this.error =
        err instanceof Error
          ? err.message
          : "Nie udało się zaktualizować presetu";
      throw err;
    } finally {
      this.isSaving = false;
    }
  }

  async updatePresetMeta(
    id: string,
    meta: { name?: string; description?: string; is_default?: boolean },
  ): Promise<StudioPreset> {
    this.isSaving = true;
    this.error = null;
    try {
      const updated = await updateStudioPreset(id, meta);
      this.presets = sortPresets(
        this.presets.map((p) => {
          if (p.id === id) return updated;
          if (
            updated.is_default &&
            p.is_default &&
            p.is_system === updated.is_system
          ) {
            return { ...p, is_default: false };
          }
          return p;
        }),
      );
      return updated;
    } catch (err) {
      this.error =
        err instanceof Error ? err.message : "Nie udało się edytować presetu";
      throw err;
    } finally {
      this.isSaving = false;
    }
  }

  async removePreset(id: string): Promise<void> {
    this.isSaving = true;
    this.error = null;
    try {
      await deleteStudioPreset(id);
      this.presets = this.presets.filter((p) => p.id !== id);
    } catch (err) {
      this.error =
        err instanceof Error ? err.message : "Nie udało się usunąć presetu";
      throw err;
    } finally {
      this.isSaving = false;
    }
  }
}

export const presetState = new PresetState();
