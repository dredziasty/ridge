<script lang="ts">
  import {
    Activity,
    ArrowDownRight,
    ArrowUpRight,
    Check,
    ChevronDown,
    ChevronUp,
    Clock,
    ListTree,
    Mountain,
    RefreshCw,
    Scissors,
    X,
  } from "@lucide/svelte";
  import {
    buildRouteLegs,
    computeSegmentStats,
    formatDuration,
  } from "@/shared/geo/elevation";
  import { Button } from "@/shared/ui";
  import { mapState } from "@/features/map/state/map.svelte";
  import { routeState } from "../state/routes.svelte";
  import ElevationChartSvg from "./elevation/ElevationChartSvg.svelte";
  import ElevationLegsTable from "./elevation/ElevationLegsTable.svelte";
  import ElevationTrimControls from "./elevation/ElevationTrimControls.svelte";

  let { panelCollapsed = false }: { panelCollapsed?: boolean } = $props();

  let minimized = $state(false);
  let showLegs = $state(false);
  let refreshNote = $state<string | null>(null);
  let refreshNoteTimer: ReturnType<typeof setTimeout> | null = null;

  $effect(() => {
    void routeState.activeRouteId;
    refreshNote = null;
    if (refreshNoteTimer !== null) {
      clearTimeout(refreshNoteTimer);
      refreshNoteTimer = null;
    }
  });

  async function handleRefreshElevation() {
    const used = await routeState.refreshActiveRouteElevation();
    if (!used) return;
    refreshNote =
      used === "gugik"
        ? "GUGiK 1 m"
        : used === "hybrid"
          ? "GUGiK + Terrarium"
          : "Terrarium";
    if (refreshNoteTimer !== null) clearTimeout(refreshNoteTimer);
    refreshNoteTimer = setTimeout(() => {
      refreshNote = null;
      refreshNoteTimer = null;
    }, 4500);
  }

  let profile = $derived(routeState.elevationProfile);
  let hasProfile = $derived(Boolean(profile && profile.length >= 2));
  let trimRange = $derived(routeState.trimRangeM);
  let visible = $derived(hasProfile || trimRange !== null);
  let totalDistM = $derived(routeState.totalReferenceDistanceM);

  $effect(() => {
    const coords = routeState.routeCoords;
    const routing = routeState.isRouting;
    if (routing || coords.length < 2) {
      if (coords.length < 2) {
        routeState.routeProfilePlaces = [];
        routeState.hoveredPoiId = null;
      }
      return;
    }

    const controller = new AbortController();
    const timer = setTimeout(() => {
      void routeState.loadRouteProfilePlaces(coords, controller.signal);
    }, 240);

    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  });

  let routeLegs = $derived(
    buildRouteLegs(
      profile,
      routeState.routeProfilePlaces,
      routeState.cumulativeDistancesM.at(-1) ?? 0,
    ),
  );
  let legsById = $derived(new Map(routeLegs.map((leg) => [leg.id, leg])));

  let trimPreviewStats = $derived.by(() => {
    if (!trimRange) return null;
    if (profile && profile.length >= 2) {
      return computeSegmentStats(profile, trimRange[0], trimRange[1]);
    }
    return {
      distanceM: Math.max(0, trimRange[1] - trimRange[0]),
      ascentM: 0,
      descentM: 0,
      estimatedMinutes: 0,
      gotPoints: 0,
    };
  });

  let trimIsModified = $derived(
    trimRange !== null && (trimRange[0] > 5 || totalDistM - trimRange[1] > 5),
  );

  function toggleTrimMode() {
    if (trimRange) {
      routeState.cancelTrim();
    } else {
      minimized = false;
      routeState.startTrim();
    }
  }

  function focusPoiOnMap(poi: { lon?: number; lat?: number }) {
    if (typeof poi.lon === "number" && typeof poi.lat === "number") {
      mapState.flyTo(poi.lon, poi.lat, 15.5);
    }
  }
</script>

{#if visible}
  <section
    aria-label="Profil wysokościowy trasy"
    class={[
      "pointer-events-none absolute right-[60px] z-15 transition-all duration-200",
      mapState.isDrawing ? "bottom-[68px]" : "bottom-3",
      panelCollapsed ? "left-3" : "left-3 md:left-[356px]",
    ]}
  >
    {#if minimized && !trimRange}
      <div class="flex justify-end">
        <button
          type="button"
          onclick={() => (minimized = false)}
          class="pointer-events-auto inline-flex h-10 items-center gap-2.5 rounded-md border border-line bg-glass px-3 text-xs text-ink shadow-panel backdrop-blur-md transition-colors hover:bg-elevated cursor-pointer"
        >
          <Activity size={14} class="text-accent" />
          <span class="font-medium">Profil wysokości</span>
          {#if routeState.ascentM !== null}
            <span class="font-mono text-[11px] text-ink-secondary tabular-nums">
              ↗ {Math.round(routeState.ascentM)} m
            </span>
          {/if}
          {#if routeState.descentM !== null}
            <span class="font-mono text-[11px] text-ink-muted tabular-nums">
              ↘ {Math.round(routeState.descentM)} m
            </span>
          {/if}
          {#if routeState.estimatedMinutes !== null}
            <span class="font-mono text-[11px] text-ink-muted tabular-nums">
              · {formatDuration(routeState.estimatedMinutes)}
            </span>
          {/if}
          <ChevronUp size={14} class="text-ink-muted" />
        </button>
      </div>
    {:else}
      <div
        class="pointer-events-auto mx-auto flex max-w-[920px] flex-col overflow-hidden rounded-lg border border-line bg-glass shadow-panel backdrop-blur-md"
      >
        <div
          class="flex flex-wrap items-center justify-between gap-2 border-b border-line-subtle px-3 py-1.5"
        >
          <div
            class="flex flex-wrap items-center gap-x-3 gap-y-1 text-[11px] text-ink-secondary"
          >
            <span class="inline-flex items-center gap-1 font-semibold text-ink">
              {#if trimRange}
                <Scissors size={13} class="text-accent" />
                <span>Przycinanie śladu</span>
              {:else}
                <Activity size={13} class="text-accent" />
                <span>Profil wysokości</span>
              {/if}
            </span>

            {#if trimRange && trimPreviewStats}
              <span class="font-mono text-ink tabular-nums">
                {(trimPreviewStats.distanceM / 1000).toFixed(2)} km
                <span class="text-ink-muted">
                  / {(totalDistM / 1000).toFixed(2)} km
                </span>
              </span>
              {#if hasProfile}
                <span class="inline-flex items-center gap-0.5 font-mono text-ink tabular-nums">
                  <ArrowUpRight size={13} class="text-accent" />
                  {Math.round(trimPreviewStats.ascentM)} m
                </span>
                <span class="inline-flex items-center gap-0.5 font-mono tabular-nums">
                  <ArrowDownRight size={13} class="text-sky-400" />
                  {Math.round(trimPreviewStats.descentM)} m
                </span>
                {#if trimPreviewStats.estimatedMinutes > 0}
                  <span class="inline-flex items-center gap-1 font-mono tabular-nums">
                    <Clock size={12} class="text-ink-muted" />
                    {formatDuration(trimPreviewStats.estimatedMinutes)}
                  </span>
                {/if}
              {/if}
            {:else}
              {#if routeState.minElevationM !== null && routeState.maxElevationM !== null}
                <span class="inline-flex items-center gap-1 font-mono tabular-nums">
                  <Mountain size={12} class="text-ink-muted" />
                  {Math.round(routeState.minElevationM)}–{Math.round(routeState.maxElevationM)} m
                </span>
              {/if}
              {#if routeState.ascentM !== null}
                <span class="inline-flex items-center gap-0.5 font-mono text-ink tabular-nums" title="Suma podejść">
                  <ArrowUpRight size={13} class="text-accent" />
                  {Math.round(routeState.ascentM)} m
                </span>
              {/if}
              {#if routeState.descentM !== null}
                <span class="inline-flex items-center gap-0.5 font-mono tabular-nums" title="Suma zejść">
                  <ArrowDownRight size={13} class="text-sky-400" />
                  {Math.round(routeState.descentM)} m
                </span>
              {/if}
              {#if routeState.estimatedMinutes !== null}
                <span class="inline-flex items-center gap-1 font-mono tabular-nums" title="Szacowany czas przejścia (Naismith)">
                  <Clock size={12} class="text-ink-muted" />
                  {formatDuration(routeState.estimatedMinutes)}
                </span>
              {/if}
              {#if routeState.gotPoints !== null}
                <span class="hidden font-mono text-ink-muted tabular-nums sm:inline" title="Orientacyjna punktacja GOT PTTK">
                  · {routeState.gotPoints} pkt GOT
                </span>
              {/if}
            {/if}
          </div>

          <div class="flex items-center gap-1.5">
            {#if trimRange}
              <Button size="sm" variant="ghost" onclick={() => routeState.cancelTrim()} class="h-6 px-2 text-[11px]">
                <X size={12} />
                <span>Anuluj</span>
              </Button>
              <Button size="sm" variant="primary" disabled={!trimIsModified} onclick={() => routeState.applyTrim()} class="h-6 px-2 text-[11px]">
                <Check size={12} />
                <span>Zastosuj</span>
              </Button>
            {:else}
              {#if routeLegs.length > 2}
                <button
                  type="button"
                  onclick={() => (showLegs = !showLegs)}
                  title="Pokaż etapy i czasy przejścia między punktami"
                  class={[
                    "inline-flex h-6 items-center gap-1 rounded-sm border px-2 text-[11px] font-medium cursor-pointer transition-colors",
                    showLegs
                      ? "border-accent/60 bg-accent-soft text-accent"
                      : "border-line-subtle bg-elevated/70 text-ink-secondary hover:border-accent/50 hover:text-ink",
                  ]}
                >
                  <ListTree size={12} />
                  <span>Etapy ({routeLegs.length - 1})</span>
                </button>
              {/if}
              {#if routeState.activeRouteId && routeState.canEditActiveRoute && !routeState.isEditingSaved}
                <button
                  type="button"
                  onclick={handleRefreshElevation}
                  disabled={routeState.isRefreshingElevation}
                  title="Przelicz i zapisz profil wysokościowy z GUGiK NMT 1 m (z fallbackiem na Terrarium)"
                  class="inline-flex h-6 items-center gap-1 rounded-sm border border-line-subtle bg-elevated/70 px-2 text-[11px] font-medium text-ink-secondary hover:border-accent/50 hover:text-ink disabled:opacity-60 cursor-pointer"
                >
                  <RefreshCw size={12} class={["text-accent", routeState.isRefreshingElevation && "animate-spin"]} />
                  <span>
                    {#if routeState.isRefreshingElevation}
                      NMT...
                    {:else if refreshNote}
                      ✓ {refreshNote}
                    {:else}
                      Odśwież NMT
                    {/if}
                  </span>
                </button>
              {/if}
              {#if routeState.routeCoords.length >= 2 && totalDistM >= 40}
                <button
                  type="button"
                  onclick={toggleTrimMode}
                  title="Przytnij początek i koniec śladu"
                  class="inline-flex h-6 items-center gap-1 rounded-sm border border-line-subtle bg-elevated/70 px-2 text-[11px] font-medium text-ink-secondary hover:border-accent/50 hover:text-ink cursor-pointer"
                >
                  <Scissors size={12} class="text-accent" />
                  <span>Przytnij</span>
                </button>
              {/if}
              <button
                type="button"
                onclick={() => (minimized = true)}
                title="Zwiń profil wysokości"
                aria-label="Zwiń profil wysokości"
                class="flex h-6 w-6 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
              >
                <ChevronDown size={14} />
              </button>
            {/if}
          </div>
        </div>

        <ElevationChartSvg {legsById} onFocusPoi={focusPoiOnMap} />

        {#if showLegs && !trimRange && routeLegs.length > 2}
          <ElevationLegsTable {routeLegs} onFocusPoi={focusPoiOnMap} />
        {/if}

        {#if trimRange}
          <ElevationTrimControls {trimRange} {totalDistM} />
        {/if}
      </div>
    {/if}
  </section>
{/if}
