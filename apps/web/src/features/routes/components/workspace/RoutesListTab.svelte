<script lang="ts">
  import {
    ArrowDownWideNarrow,
    ArrowUpNarrowWide,
    LoaderCircle,
    Map as MapIcon,
    Maximize2,
    Plus,
    Route,
    Search,
    Tag,
    Upload,
  } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import type { RouteSummary } from "../../api/routesApi";
  import {
    routeState,
    type PrintStatusFilter,
    type RouteOwnershipFilter,
    type RouteSortBy,
  } from "../../state/routes.svelte";
  import RouteListCard from "./RouteListCard.svelte";

  let {
    copyingId,
    onStartNewRoute,
    onRequestImport,
    onOpenRouteInStudio,
    onOpenDetails,
    onOpenShare,
    onRequestDelete,
    onRequestLeave,
    onCopyRoute,
  }: {
    copyingId: string | null;
    onStartNewRoute: () => void;
    onRequestImport: () => void;
    onOpenRouteInStudio: (id: string) => void;
    onOpenDetails: (item: RouteSummary) => void;
    onOpenShare: (item: RouteSummary) => void;
    onRequestDelete: (item: RouteSummary) => void;
    onRequestLeave: (item: RouteSummary) => void;
    onCopyRoute: (item: RouteSummary) => void;
  } = $props();

  const ownershipFilterOptions: readonly {
    value: RouteOwnershipFilter;
    label: string;
  }[] = [
    { value: "all", label: "Wszystkie" },
    { value: "mine", label: "Moje" },
    { value: "shared", label: "Udostępnione" },
  ];

  const statusFilterOptions: readonly {
    value: PrintStatusFilter;
    label: string;
  }[] = [
    { value: "all", label: "Wszystkie" },
    { value: "planned", label: "Do wydruku" },
    { value: "printed", label: "Wydrukowane" },
    { value: "unprinted", label: "Nowe" },
  ];

  const sortOptions: readonly {
    value: RouteSortBy;
    label: string;
    title: string;
  }[] = [
    {
      value: "created",
      label: "Dodano",
      title: "Sortuj po dacie utworzenia trasy",
    },
    {
      value: "trip_date",
      label: "Wycieczka",
      title: "Sortuj po dacie wycieczki (trasy bez daty na końcu)",
    },
  ];

  let filteredRoutes = $derived(routeState.filteredSavedRoutes);
  let hasActiveFilters = $derived(
    routeState.searchQuery.trim().length > 0 ||
      routeState.selectedTagFilter !== null ||
      routeState.printStatusFilter !== "all" ||
      routeState.ownershipFilter !== "all",
  );

  function clearFilters() {
    routeState.searchQuery = "";
    routeState.selectedTagFilter = null;
    routeState.printStatusFilter = "all";
    routeState.ownershipFilter = "all";
  }

  function formatRoutesCount(n: number): string {
    const mod10 = n % 10;
    const mod100 = n % 100;
    if (n === 1) return "1 trasa";
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return `${n} trasy`;
    }
    return `${n} tras`;
  }
</script>

<div class="grid grid-cols-2 gap-2">
  <Button variant="primary" size="sm" onclick={onStartNewRoute}>
    <Plus size={14} />
    <span>Nowa trasa</span>
  </Button>
  <Button variant="secondary" size="sm" onclick={onRequestImport}>
    <Upload size={14} />
    <span>Import GPX</span>
  </Button>
</div>

{#if routeState.savedRoutes.length > 0}
  <div class="flex items-center gap-1.5">
    <button
      type="button"
      onclick={() =>
        void routeState.setShowAllRoutesOnMap(
          !routeState.showAllRoutesOnMap,
          !routeState.showAllRoutesOnMap && !routeState.activeRouteId,
        )}
      class={[
        "inline-flex h-8 flex-1 items-center justify-center gap-1.5 rounded-sm border px-2.5 text-xs font-medium transition-colors cursor-pointer",
        routeState.showAllRoutesOnMap
          ? "border-accent/55 bg-accent-soft text-accent"
          : "border-line-subtle bg-elevated/60 text-ink-secondary hover:border-line hover:text-ink",
      ]}
    >
      {#if routeState.isLoadingGeometries}
        <LoaderCircle size={13} class="animate-spin" />
      {:else}
        <MapIcon size={13} />
      {/if}
      <span>
        {routeState.showAllRoutesOnMap
          ? "Ukryj wszystkie na mapie"
          : "Pokaż wszystkie na mapie"}
      </span>
    </button>

    {#if routeState.showAllRoutesOnMap}
      <button
        type="button"
        onclick={() => routeState.triggerFitAllRoutes()}
        title="Dopasuj widok mapy do widocznych tras"
        aria-label="Dopasuj widok mapy do widocznych tras"
        class="flex h-8 w-8 shrink-0 items-center justify-center rounded-sm border border-line-subtle bg-elevated/60 text-ink-secondary hover:border-line hover:text-ink cursor-pointer"
      >
        <Maximize2 size={13} />
      </button>
    {/if}
  </div>

  {#if routeState.hasSharedRoutes}
    <div class="flex flex-wrap gap-1">
      {#each ownershipFilterOptions as opt (opt.value)}
        <button
          type="button"
          onclick={() => (routeState.ownershipFilter = opt.value)}
          class={[
            "rounded-sm border px-2 py-0.5 text-[11px] font-medium transition-colors cursor-pointer",
            routeState.ownershipFilter === opt.value
              ? "border-accent/60 bg-accent-soft text-accent"
              : "border-line-subtle bg-elevated/45 text-ink-muted hover:border-line hover:text-ink",
          ]}
        >
          {opt.label}
        </button>
      {/each}
    </div>
  {/if}

  <div class="flex flex-wrap gap-1">
    {#each statusFilterOptions as opt (opt.value)}
      <button
        type="button"
        onclick={() => (routeState.printStatusFilter = opt.value)}
        class={[
          "rounded-sm border px-2 py-0.5 text-[11px] font-medium transition-colors cursor-pointer",
          routeState.printStatusFilter === opt.value
            ? "border-accent/60 bg-accent-soft text-accent"
            : "border-line-subtle bg-elevated/45 text-ink-muted hover:border-line hover:text-ink",
        ]}
      >
        {opt.label}
      </button>
    {/each}
  </div>

  {#if routeState.availableTags.length > 0}
    <div class="flex flex-wrap items-center gap-1">
      {#each routeState.availableTags as item (item.tag)}
        {@const active = routeState.selectedTagFilter === item.tag}
        <button
          type="button"
          onclick={() =>
            (routeState.selectedTagFilter = active ? null : item.tag)}
          class={[
            "inline-flex items-center gap-1 rounded-sm border px-1.5 py-0.5 text-[10px] font-medium transition-colors cursor-pointer",
            active
              ? "border-accent/60 bg-accent-soft text-accent"
              : "border-line-subtle bg-elevated/40 text-ink-muted hover:border-line hover:text-ink",
          ]}
        >
          <Tag size={9} />
          <span>{item.tag}</span>
          <span class="font-mono opacity-70">{item.count}</span>
        </button>
      {/each}
    </div>
  {/if}
{/if}

{#if routeState.savedRoutes.length > 3}
  <div class="relative">
    <Search
      size={14}
      class="pointer-events-none absolute top-1/2 left-2.5 -translate-y-1/2 text-ink-muted"
    />
    <input
      type="text"
      bind:value={routeState.searchQuery}
      placeholder="Szukaj trasy lub tagu..."
      class="h-8 w-full rounded-sm border border-line bg-elevated/70 pr-2.5 pl-8 text-xs text-ink placeholder:text-ink-muted outline-none focus:border-accent"
    />
  </div>
{/if}

{#if routeState.savedRoutes.length > 1}
  <div class="flex items-center justify-between gap-2 pt-0.5">
    <span class="font-mono text-[10px] text-ink-muted tabular-nums">
      {#if hasActiveFilters}
        {filteredRoutes.length} / {routeState.savedRoutes.length}
      {:else}
        {formatRoutesCount(routeState.savedRoutes.length)}
      {/if}
    </span>

    <div class="flex items-center gap-1">
      <div
        role="group"
        aria-label="Sortowanie tras"
        class="inline-flex rounded-sm border border-line-subtle bg-elevated/45 p-0.5"
      >
        {#each sortOptions as opt (opt.value)}
          <button
            type="button"
            onclick={() => routeState.setSortBy(opt.value)}
            title={opt.title}
            aria-pressed={routeState.sortBy === opt.value}
            class={[
              "rounded-[4px] px-2 py-0.5 text-[10px] font-medium transition-colors cursor-pointer",
              routeState.sortBy === opt.value
                ? "bg-accent-soft text-accent"
                : "text-ink-muted hover:text-ink",
            ]}
          >
            {opt.label}
          </button>
        {/each}
      </div>

      <button
        type="button"
        onclick={() => routeState.toggleSortDir()}
        title={routeState.sortDir === "desc"
          ? "Malejąco (najnowsze pierwsze) — kliknij, aby odwrócić"
          : "Rosnąco (najstarsze pierwsze) — kliknij, aby odwrócić"}
        aria-label={routeState.sortDir === "desc"
          ? "Zmień kierunek sortowania na rosnący"
          : "Zmień kierunek sortowania na malejący"}
        class="flex h-6 w-6 shrink-0 items-center justify-center rounded-sm border border-line-subtle bg-elevated/45 text-ink-muted transition-colors hover:border-line hover:text-ink cursor-pointer"
      >
        {#if routeState.sortDir === "desc"}
          <ArrowDownWideNarrow size={13} />
        {:else}
          <ArrowUpNarrowWide size={13} />
        {/if}
      </button>
    </div>
  </div>
{/if}

{#if routeState.savedRoutes.length === 0}
  <div
    class="flex flex-col items-center gap-2 rounded-md border border-dashed border-line px-4 py-8 text-center"
  >
    <Route size={22} class="text-ink-muted" />
    <p class="m-0 text-xs font-medium text-ink">Brak zapisanych tras</p>
    <p class="m-0 text-[11px] text-ink-muted">
      Narysuj trasę na mapie albo przeciągnij plik .gpx na okno.
    </p>
  </div>
{:else if filteredRoutes.length === 0}
  <div class="flex flex-col items-center gap-2 py-6 text-center">
    <p class="m-0 text-xs text-ink-muted">
      Brak tras pasujących do wybranych filtrów.
    </p>
    {#if hasActiveFilters}
      <Button size="sm" variant="ghost" onclick={clearFilters}>
        Wyczyść filtry
      </Button>
    {/if}
  </div>
{:else}
  <ul class="m-0 flex list-none flex-col gap-1.5 p-0">
    {#each filteredRoutes as item (item.id)}
      <RouteListCard
        {item}
        isActive={routeState.activeRouteId === item.id}
        copying={copyingId === item.id}
        onOpenStudio={() => onOpenRouteInStudio(item.id)}
        onOpenDetails={() => onOpenDetails(item)}
        onOpenShare={() => onOpenShare(item)}
        onRequestDelete={() => onRequestDelete(item)}
        onRequestLeave={() => onRequestLeave(item)}
        onCopyRoute={() => onCopyRoute(item)}
      />
    {/each}
  </ul>
{/if}
