<script lang="ts">
  import { untrack } from "svelte";
  import { Plus, Save } from "@lucide/svelte";
  import {
    DEFAULT_PROVIDER_MAX_ZOOM,
    MAX_ZOOM_LIMIT,
  } from "@/shared/geo/mapStyles";
  import type { BasemapProvider } from "@/shared/geo/mapTypes";
  import { Button, Modal } from "@/shared/ui";
  import { adminState } from "../state/admin.svelte";

  let {
    open = $bindable(false),
    editingProvider = null,
  }: {
    open: boolean;
    editingProvider: BasemapProvider | null;
  } = $props();

  let id = $state("");
  let name = $state("");
  let group = $state("Własne");
  let kind = $state<"raster" | "vector">("raster");
  let url = $state("");
  let tileSize = $state<256 | 512>(256);
  let maxZoom = $state(DEFAULT_PROVIDER_MAX_ZOOM);
  let attribution = $state("");
  let error = $state("");
  let busy = $state(false);

  const isEdit = $derived(editingProvider !== null);
  const formId = "provider-form-modal";

  let wasOpen = false;

  $effect(() => {
    if (!open) {
      wasOpen = false;
      return;
    }
    if (wasOpen) return;
    wasOpen = true;

    untrack(() => {
      error = "";
      if (editingProvider) {
        id = editingProvider.id;
        name = editingProvider.name;
        group = editingProvider.group;
        kind = editingProvider.kind === "vector" ? "vector" : "raster";
        url = editingProvider.url;
        tileSize = editingProvider.tile_size === 512 ? 512 : 256;
        maxZoom = editingProvider.max_zoom;
        attribution = editingProvider.attribution;
      } else {
        id = "";
        name = "";
        group = "Własne";
        kind = "raster";
        url = "";
        tileSize = 256;
        maxZoom = DEFAULT_PROVIDER_MAX_ZOOM;
        attribution = "";
      }
    });
  });

  async function handleSubmit(e: SubmitEvent) {
    e.preventDefault();
    error = "";
    busy = true;
    try {
      const normalizedTileSize = Number(tileSize) === 512 ? 512 : 256;
      const normalizedMaxZoom = Math.round(
        Number(maxZoom) || DEFAULT_PROVIDER_MAX_ZOOM,
      );
      if (editingProvider) {
        await adminState.updateProvider(editingProvider.id, {
          name: name.trim(),
          group: group.trim() || "Własne",
          kind,
          url: url.trim(),
          tile_size: normalizedTileSize,
          max_zoom: normalizedMaxZoom,
          attribution: attribution.trim(),
        });
      } else {
        await adminState.addProvider({
          id: id.trim().toLowerCase().replace(/\s+/g, "-"),
          name: name.trim(),
          group: group.trim() || "Własne",
          kind,
          url: url.trim(),
          tile_size: normalizedTileSize,
          max_zoom: normalizedMaxZoom,
          attribution: attribution.trim(),
        });
      }
      open = false;
    } catch (err) {
      error = err instanceof Error ? err.message : "Błąd zapisu";
    } finally {
      busy = false;
    }
  }
</script>

<Modal
  bind:open
  size="lg"
  title={isEdit ? "Edytuj mapę bazową" : "Dodaj nową mapę bazową"}
  dismissible={!busy}
>
  <form id={formId} class="flex flex-col gap-3" onsubmit={handleSubmit}>
    <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
      <label class="flex flex-col gap-1">
        <span class="text-xs text-ink-secondary">
          {isEdit ? "ID (niezmienne)" : "ID (unikalny klucz)"}
        </span>
        <input
          type="text"
          bind:value={id}
          placeholder="np. cyclosm"
          required={!isEdit}
          disabled={isEdit}
          class={[
            "h-9 rounded-sm border px-2.5 text-[13px] outline-none",
            isEdit
              ? "border-line-subtle bg-elevated/50 font-mono text-xs text-ink-muted cursor-not-allowed"
              : "border-line bg-elevated text-ink placeholder:text-ink-muted focus:border-accent",
          ]}
        />
      </label>

      <label class="flex flex-col gap-1">
        <span class="text-xs text-ink-secondary">Nazwa wyświetlana</span>
        <input
          type="text"
          bind:value={name}
          placeholder="np. CyclOSM (Rowerowa)"
          required
          class="h-9 rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
        />
      </label>
    </div>

    <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
      <label class="flex flex-col gap-1">
        <span class="text-xs text-ink-secondary">Kategoria / Grupa</span>
        <input
          type="text"
          bind:value={group}
          placeholder="np. Górskie / Własne"
          class="h-9 rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
        />
      </label>

      <label class="flex flex-col gap-1">
        <span class="text-xs text-ink-secondary">Typ kafelków</span>
        <select
          bind:value={kind}
          class="h-9 rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink outline-none focus:border-accent"
        >
          <option value="raster" class="bg-surface">Raster (PNG / JPG)</option>
          <option value="vector" class="bg-surface">Vector (style.json)</option>
        </select>
      </label>
    </div>

    <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
      <label class="flex flex-col gap-1">
        <span class="text-xs text-ink-secondary">
          Maks. zoom (1–{MAX_ZOOM_LIMIT})
        </span>
        <input
          type="number"
          bind:value={maxZoom}
          min="1"
          max={MAX_ZOOM_LIMIT}
          required
          class="h-9 rounded-sm border border-line bg-elevated px-2.5 font-mono text-[13px] text-ink outline-none focus:border-accent"
        />
      </label>

      <label class="flex flex-col gap-1">
        <span class="text-xs text-ink-secondary">Rozmiar kafelka</span>
        <select
          bind:value={tileSize}
          class="h-9 rounded-sm border border-line bg-elevated px-2.5 font-mono text-[13px] text-ink outline-none focus:border-accent"
        >
          <option value={256} class="bg-surface">256 px</option>
          <option value={512} class="bg-surface">512 px</option>
        </select>
      </label>
    </div>

    <label class="flex flex-col gap-1">
      <span class="text-xs text-ink-secondary">Adres URL kafelków</span>
      <input
        type="text"
        bind:value={url}
        placeholder="https://.../{'{z}'}/{'{x}'}/{'{y}'}.png"
        required
        class="h-9 rounded-sm border border-line bg-elevated px-2.5 font-mono text-xs text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
    </label>

    <label class="flex flex-col gap-1">
      <span class="text-xs text-ink-secondary">
        Atrybucja / źródło (opcjonalnie)
      </span>
      <input
        type="text"
        bind:value={attribution}
        placeholder="np. © OpenStreetMap"
        class="h-9 rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
    </label>

    {#if error}
      <p
        class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
      >
        {error}
      </p>
    {/if}
  </form>

  {#snippet footer()}
    <Button variant="secondary" onclick={() => (open = false)} disabled={busy}>
      Anuluj
    </Button>
    <Button type="submit" form={formId} variant="primary" disabled={busy}>
      {#if isEdit}
        <Save size={14} />
        <span>{busy ? "Zapisywanie..." : "Zapisz zmiany"}</span>
      {:else}
        <Plus size={14} />
        <span>{busy ? "Zapisywanie..." : "Dodaj mapę"}</span>
      {/if}
    </Button>
  {/snippet}
</Modal>
