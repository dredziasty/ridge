<script lang="ts">
  import type { Snippet } from "svelte";
  import { Layers, LoaderCircle, Maximize2, Minus, Plus } from "@lucide/svelte";
  import type { BasemapProvider } from "@/shared/geo/mapTypes";
  import { Popover, SliderField, Switch } from "@/shared/ui";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { mapState } from "../state/map.svelte";

  let { toolbarExtra }: { toolbarExtra?: Snippet } = $props();

  let layersOpen = $state(false);

  let groupedBasemaps = $derived.by(() => {
    const groups = new Map<string, BasemapProvider[]>();
    for (const b of mapState.mapConfig?.basemaps ?? []) {
      if (!b.enabled) continue;
      const list = groups.get(b.group) ?? [];
      list.push(b);
      groups.set(b.group, list);
    }
    return Array.from(groups.entries());
  });
</script>

<div
  class="pointer-events-none absolute top-3 right-3 z-20 flex flex-col items-end gap-2"
>
  <!-- Górny wiersz: opcjonalny status w tle + 2D/3D + Warstwy -->
  <div class="flex items-center gap-2">
    {@render toolbarExtra?.()}
    <div
      class="pointer-events-auto inline-flex h-10 items-center gap-0.5 rounded-md border border-line bg-glass p-1 shadow-panel backdrop-blur-md"
    >
      <button
        type="button"
        onclick={() => mapState.setIs3D(false)}
        class={[
          "h-full rounded-[6px] px-2.5 text-xs font-semibold transition-colors cursor-pointer",
          !mapState.is3D
            ? "bg-accent text-white shadow-xs"
            : "text-ink-muted hover:text-ink",
        ]}
      >
        2D
      </button>
      <button
        type="button"
        onclick={() => mapState.setIs3D(true)}
        class={[
          "h-full rounded-[6px] px-2.5 text-xs font-semibold transition-colors cursor-pointer",
          mapState.is3D
            ? "bg-accent text-white shadow-xs"
            : "text-ink-muted hover:text-ink",
        ]}
      >
        3D
      </button>
    </div>

    <div class="pointer-events-auto">
      <Popover
        bind:open={layersOpen}
        align="right"
        side="bottom"
        panelClass="w-76"
      >
        {#snippet trigger()}
          <button
            type="button"
            onclick={() => (layersOpen = !layersOpen)}
            aria-expanded={layersOpen}
            class={[
              "inline-flex h-10 items-center gap-2 rounded-md border px-3 text-xs font-medium shadow-panel backdrop-blur-md transition-colors cursor-pointer",
              layersOpen
                ? "border-accent/50 bg-accent-soft text-accent"
                : "border-line bg-glass text-ink hover:bg-elevated",
            ]}
          >
            <Layers size={15} />
            <span>Warstwy</span>
          </button>
        {/snippet}

        <div class="flex flex-col gap-3.5">
          <div class="flex flex-col gap-1.5">
            <span
              class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
            >
              Podkład mapy
            </span>
            <select
              value={mapState.basemap}
              onchange={(e) => mapState.setBasemap(e.currentTarget.value)}
              disabled={!mapState.mapConfig}
              class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink outline-none focus:border-accent"
            >
              {#each groupedBasemaps as [groupName, items] (groupName)}
                <optgroup label={groupName} class="bg-surface text-ink">
                  {#each items as item (item.id)}
                    <option value={item.id}>{item.name}</option>
                  {/each}
                </optgroup>
              {/each}
            </select>
          </div>

          <div class="border-t border-line-subtle pt-3">
            <SliderField
              label="Skala rzeźby 3D"
              bind:value={() => mapState.exaggeration, (v) => mapState.setExaggeration(v)}
              min={0}
              max={3}
              step={0.1}
              inputStep={0.1}
              precision={1}
              unit="×"
              disabled={!mapState.is3D}
            />
          </div>

          <div class="flex flex-col gap-2.5 border-t border-line-subtle pt-3">
            <span
              class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
            >
              Nakładki
            </span>
            <Switch
              label="Szlaki wektorowe"
              checked={mapState.layers.trailsVector}
              onchange={(next) => mapState.setLayer("trailsVector", next)}
            />
            <Switch
              label="Cieniowanie terenu"
              checked={mapState.layers.hillshade}
              onchange={(next) => mapState.setLayer("hillshade", next)}
            />
            <Switch
              label="Szlaki piesze"
              checked={mapState.layers.trailsHiking}
              onchange={(next) => mapState.setLayer("trailsHiking", next)}
            />
            <Switch
              label="Aktywna trasa"
              checked={mapState.layers.route}
              onchange={(next) => mapState.setLayer("route", next)}
            />
            <Switch
              label="Zdjęcia na trasie"
              checked={mapState.layers.photos}
              onchange={(next) => mapState.setLayer("photos", next)}
            />
            <div class="flex items-center justify-between gap-2">
              <div class="min-w-0 flex-1">
                <Switch
                  label="Wszystkie trasy"
                  checked={routeState.showAllRoutesOnMap}
                  onchange={(next) =>
                    void routeState.setShowAllRoutesOnMap(
                      next,
                      next && !routeState.activeRouteId,
                    )}
                />
              </div>
              {#if routeState.showAllRoutesOnMap}
                <button
                  type="button"
                  onclick={() => routeState.triggerFitAllRoutes()}
                  title="Dopasuj widok do wszystkich tras"
                  aria-label="Dopasuj widok do wszystkich tras"
                  class="flex h-6 w-6 shrink-0 items-center justify-center rounded-sm border border-line-subtle bg-elevated/60 text-ink-muted hover:border-line hover:text-ink cursor-pointer"
                >
                  {#if routeState.isLoadingGeometries}
                    <LoaderCircle size={12} class="animate-spin" />
                  {:else}
                    <Maximize2 size={12} />
                  {/if}
                </button>
              {/if}
            </div>
          </div>
        </div>
      </Popover>
    </div>
  </div>
</div>

<!-- Własne kontrolki nawigacji: Zoom + / - / Kompas (nad przyciskiem atrybucji) -->
<div
  class="pointer-events-auto absolute right-3 bottom-[60px] z-20 flex w-10 flex-col overflow-hidden rounded-md border border-line bg-glass shadow-panel backdrop-blur-md"
>
    <button
      type="button"
      onclick={() => mapState.zoomIn()}
      title="Przybliż"
      aria-label="Przybliż mapę"
      class="flex h-9 w-full items-center justify-center text-ink-secondary transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
    >
      <Plus size={16} />
    </button>

    <div class="h-px w-full bg-line-subtle"></div>

    <button
      type="button"
      onclick={() => mapState.zoomOut()}
      title="Oddal"
      aria-label="Oddal mapę"
      class="flex h-9 w-full items-center justify-center text-ink-secondary transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
    >
      <Minus size={16} />
    </button>

    <div class="h-px w-full bg-line-subtle"></div>

    <button
      type="button"
      onclick={() => mapState.resetNorth()}
      title="Ustaw północ u góry"
      aria-label="Resetuj orientację mapy na północ"
      class="flex h-9 w-full items-center justify-center transition-colors hover:bg-elevated cursor-pointer"
      style="perspective: 120px;"
    >
      <svg
        width="18"
        height="18"
        viewBox="0 0 24 24"
        style={`transform: rotateX(${mapState.pitch * 0.65}deg) rotateZ(${-mapState.bearing}deg);`}
        class="transition-transform duration-75"
      >
        <!-- Północ (akcent) -->
        <polygon points="12,3 16,12 12,10.5 8,12" fill="var(--color-accent)" />
        <!-- Południe -->
        <polygon
          points="12,21 16,12 12,13.5 8,12"
          fill="var(--color-ink-muted)"
        />
      </svg>
    </button>
  </div>
