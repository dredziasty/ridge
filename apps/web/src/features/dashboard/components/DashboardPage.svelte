<script lang="ts">
  import { onMount } from "svelte";
  import { ArrowLeft, ChartColumn, Compass, LoaderCircle } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Button, SegmentedControl } from "@/shared/ui";
  import UserMenu from "@/features/auth/components/UserMenu.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import type { StatsScope } from "../model/dashboardTypes";
  import { dashboardState } from "../state/dashboard.svelte";
  import ActivityChartSection from "./ActivityChartSection.svelte";
  import RecordsSection from "./RecordsSection.svelte";
  import StatsKpiGrid from "./StatsKpiGrid.svelte";
  import TagRankingSection from "./TagRankingSection.svelte";

  const scopeOptions: readonly { value: StatsScope; label: string }[] = [
    { value: "all", label: "Wszystkie" },
    { value: "mine", label: "Moje" },
    { value: "shared", label: "Udostępnione" },
  ];

  let openingRouteId = $state<string | null>(null);

  let selectedYearValue = $derived(
    dashboardState.year === null ? "all" : String(dashboardState.year),
  );

  let showScopeFilter = $derived(
    Boolean(dashboardState.stats?.has_shared_routes) ||
      dashboardState.scope !== "all",
  );

  let hasAvailableYears = $derived(
    (dashboardState.stats?.available_years.length ?? 0) > 0 ||
      dashboardState.year !== null,
  );

  let showFilterBar = $derived(showScopeFilter || hasAvailableYears);

  onMount(() => {
    void dashboardState.load();
    const unsubscribeLive = dashboardState.subscribeLive();
    return () => {
      unsubscribeLive();
    };
  });

  function handleYearChange(e: Event) {
    const raw = (e.currentTarget as HTMLSelectElement).value;
    if (raw === "all") {
      dashboardState.setYear(null);
      return;
    }
    const parsed = Number.parseInt(raw, 10);
    if (Number.isFinite(parsed)) {
      dashboardState.setYear(parsed);
    }
  }

  async function handleOpenRoute(routeId: string) {
    if (openingRouteId !== null) return;
    openingRouteId = routeId;
    try {
      const ok = await routeState.loadSavedRoute(routeId);
      if (ok) {
        await navigateTo("/");
      }
    } finally {
      openingRouteId = null;
    }
  }
</script>

<div class="min-h-screen w-full bg-canvas text-ink">
  <header
    class="sticky top-0 z-10 flex h-13 items-center justify-between gap-3 border-b border-line bg-surface/90 px-4 backdrop-blur-md"
  >
    <div class="flex items-center gap-3">
      <Button size="sm" variant="ghost" onclick={() => navigateTo("/")}>
        <ArrowLeft size={15} />
        <span>Mapa</span>
      </Button>

      <div class="h-5 w-px bg-line-subtle"></div>

      <div
        class="flex h-7 w-7 items-center justify-center rounded-sm bg-accent-soft text-accent"
      >
        <ChartColumn size={15} />
      </div>
      <h1 class="m-0 text-sm font-semibold text-ink">Ridge · Statystyki</h1>
    </div>

    <UserMenu />
  </header>

  <main class="mx-auto flex max-w-6xl flex-col gap-5 p-5">
    {#if showFilterBar}
      <div class="flex flex-wrap items-center gap-3">
        {#if showScopeFilter}
          <SegmentedControl
            bind:value={
              () => dashboardState.scope,
              (v) => dashboardState.setScope(v)
            }
            options={scopeOptions}
            size="sm"
            fullWidth={false}
          />
        {/if}

        {#if hasAvailableYears}
          <select
            value={selectedYearValue}
            onchange={handleYearChange}
            aria-label="Zakres lat"
            class="h-8 rounded-sm border border-line bg-surface px-2.5 font-mono text-xs text-ink outline-none focus:border-accent"
          >
            <option value="all" class="bg-surface">Wszystkie lata</option>
            {#each dashboardState.stats?.available_years ?? [] as y (y)}
              <option value={String(y)} class="bg-surface">{y}</option>
            {/each}
          </select>
        {/if}
      </div>
    {/if}

    {#if dashboardState.error}
      <div
        role="alert"
        class="flex items-center justify-between gap-3 rounded-lg border border-danger/35 bg-danger-soft px-4 py-3 text-xs text-danger"
      >
        <span>{dashboardState.error}</span>
        <Button
          size="sm"
          variant="secondary"
          onclick={() => void dashboardState.load()}
        >
          Spróbuj ponownie
        </Button>
      </div>
    {/if}

    {#if !dashboardState.stats && dashboardState.isLoading}
      <div
        class="flex flex-col items-center justify-center gap-3 rounded-lg border border-line bg-surface py-20 text-ink-muted"
      >
        <LoaderCircle size={22} class="animate-spin text-accent" />
        <span class="text-xs">Ładowanie statystyk...</span>
      </div>
    {:else if dashboardState.stats}
      {@const stats = dashboardState.stats}

      {#if stats.totals.trip_count === 0}
        <section
          class="flex flex-col items-center gap-3 rounded-lg border border-dashed border-line bg-surface px-6 py-16 text-center"
        >
          <div
            class="flex h-11 w-11 items-center justify-center rounded-md bg-accent-soft text-accent"
          >
            <Compass size={22} />
          </div>
          <h2 class="m-0 text-sm font-semibold text-ink">Brak wycieczek</h2>
          <p class="m-0 text-xs text-ink-muted">
            {#if dashboardState.scope !== "all" || dashboardState.year !== null}
              Brak tras dla wybranych filtrów.
            {:else}
              Narysuj trasę na mapie albo zaimportuj plik GPX.
            {/if}
          </p>
          <div class="flex items-center gap-2 pt-1">
            {#if dashboardState.scope !== "all" || dashboardState.year !== null}
              <Button
                size="sm"
                variant="secondary"
                onclick={() => {
                  dashboardState.scope = "all";
                  dashboardState.year = null;
                  void dashboardState.load();
                }}
              >
                Wyczyść filtry
              </Button>
            {:else}
              <Button size="sm" variant="primary" onclick={() => navigateTo("/")}>
                <ArrowLeft size={14} />
                <span>Mapa</span>
              </Button>
            {/if}
          </div>
        </section>
      {:else}
        <StatsKpiGrid totals={stats.totals} scope={stats.scope} />

        <ActivityChartSection
          buckets={stats.timeline}
          granularity={stats.timeline_granularity}
          selectedYear={stats.year}
          undatedCount={stats.undated_count}
          onSelectYear={(y) => dashboardState.setYear(y)}
        />

        <div class="grid grid-cols-1 gap-5 lg:grid-cols-2">
          <RecordsSection
            records={stats.records}
            {openingRouteId}
            onOpenRoute={(id) => void handleOpenRoute(id)}
          />
          <TagRankingSection tags={stats.tags} />
        </div>
      {/if}
    {/if}
  </main>
</div>
