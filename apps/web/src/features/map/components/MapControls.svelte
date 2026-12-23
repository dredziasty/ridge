<script lang="ts">
  import type { Snippet } from "svelte";
  import { Layers, LoaderCircle, Maximize2, Minus, Plus } from "@lucide/svelte";
  import type { BasemapProvider } from "@/shared/geo/mapTypes";
  import { ROUTE_COLORS } from "@/shared/geo/routeColors";
  import {
    Button,
    ColorSwatches,
    Popover,
    SegmentedControl,
    SliderField,
    Switch,
  } from "@/shared/ui";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { mapState } from "../state/map.svelte";

  let { toolbarExtra }: { toolbarExtra?: Snippet } = $props();

  const mapModeOptions = [
    { value: "2d", label: "2D" },
    { value: "3d", label: "3D" },
  ] as const;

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
    <SegmentedControl
      value={mapState.is3D ? "3d" : "2d"}
      options={mapModeOptions}
      variant="glass"
      size="md"
      fullWidth={false}
      onchange={(v) => mapState.setIs3D(v === "3d")}
      class="pointer-events-auto"
    />

    <div class="pointer-events-auto">
      <Popover
        bind:open={layersOpen}
        align="right"
        side="bottom"
        panelClass="w-76"
      >
        {#snippet trigger()}
          <Button
            variant="glass"
            size="lg"
            active={layersOpen}
            onclick={() => (layersOpen = !layersOpen)}
            aria-expanded={layersOpen}
          >
            <Layers size={15} />
            <span>Warstwy</span>
          </Button>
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
            {#if !demoStore.isDemoActive}
              <Switch
                label="Zdjęcia na trasie"
                checked={mapState.layers.photos}
                onchange={(next) => mapState.setLayer("photos", next)}
              />
            {/if}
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
                <Button
                  variant="secondary"
                  size="icon-xs"
                  onclick={() => routeState.triggerFitAllRoutes()}
                  title="Dopasuj widok do wszystkich tras"
                  aria-label="Dopasuj widok do wszystkich tras"
                  class="border-line-subtle bg-elevated/60 text-ink-muted"
                >
                  {#if routeState.isLoadingGeometries}
                    <LoaderCircle size={12} class="animate-spin" />
                  {:else}
                    <Maximize2 size={12} />
                  {/if}
                </Button>
              {/if}
            </div>
          </div>

          <div class="flex flex-col gap-2.5 border-t border-line-subtle pt-3">
            <span
              class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
            >
              Kolory tras
            </span>
            <div class="flex flex-col gap-1.5">
              <span class="text-xs text-ink-secondary">Planowanie</span>
              <ColorSwatches
                bind:value={
                  () => mapState.planningRouteColor,
                  (v) => mapState.setPlanningRouteColor(v)
                }
                options={ROUTE_COLORS}
                allowCustom
              />
            </div>
            <div class="flex flex-col gap-1.5">
              <span class="text-xs text-ink-secondary">Wyświetlanie</span>
              <ColorSwatches
                bind:value={
                  () => mapState.displayRouteColor,
                  (v) => mapState.setDisplayRouteColor(v)
                }
                options={ROUTE_COLORS}
                allowCustom
              />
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
  <Button
    variant="ghost"
    size="icon"
    rounded="none"
    onclick={() => mapState.zoomIn()}
    title="Przybliż"
    aria-label="Przybliż mapę"
    class="w-full border-0"
  >
    <Plus size={16} />
  </Button>

  <div class="h-px w-full bg-line-subtle"></div>

  <Button
    variant="ghost"
    size="icon"
    rounded="none"
    onclick={() => mapState.zoomOut()}
    title="Oddal"
    aria-label="Oddal mapę"
    class="w-full border-0"
  >
    <Minus size={16} />
  </Button>

  <div class="h-px w-full bg-line-subtle"></div>

  <Button
    variant="ghost"
    size="icon"
    rounded="none"
    onclick={() => mapState.resetNorth()}
    title="Ustaw północ u góry"
    aria-label="Resetuj orientację mapy na północ"
    class="w-full border-0"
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
  </Button>
  </div>
