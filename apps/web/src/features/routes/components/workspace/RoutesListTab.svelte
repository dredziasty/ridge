<script lang="ts">
  import {
    ArrowDownWideNarrow,
    ArrowUpNarrowWide,
    Plus,
    Route,
    Search,
    Tag,
    Upload,
  } from "@lucide/svelte";
  import { Button, Chip, InputField, SegmentedControl } from "@/shared/ui";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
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
    onEditRoute,
    onExportGpx,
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
    onEditRoute: (item: RouteSummary) => void;
    onExportGpx: (item: RouteSummary) => void;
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
    { value: "unprinted", label: "Bez wydruku" },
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
      title: "Sortuj po dacie wycieczki",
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
  {#if !demoStore.isDemoActive}
    <div class="flex flex-wrap gap-1">
      {#each statusFilterOptions as opt (opt.value)}
        <Chip
          size="sm"
          active={routeState.printStatusFilter === opt.value}
          onclick={() => (routeState.printStatusFilter = opt.value)}
        >
          {opt.label}
        </Chip>
      {/each}
    </div>
  {/if}

  {#if routeState.availableTags.length > 0}
    <div class="flex flex-wrap items-center gap-1">
      {#each routeState.availableTags as item (item.tag)}
        {@const active = routeState.selectedTagFilter === item.tag}
        <Chip
          size="xs"
          {active}
          onclick={() =>
            (routeState.selectedTagFilter = active ? null : item.tag)}
        >
          <Tag size={9} />
          <span>{item.tag}</span>
          <span class="font-mono opacity-70">{item.count}</span>
        </Chip>
      {/each}
    </div>
  {/if}
{/if}

{#if routeState.savedRoutes.length > 3}
  <InputField
    size="sm"
    bind:value={routeState.searchQuery}
    placeholder="Szukaj trasy lub tagu..."
    aria-label="Szukaj trasy lub tagu"
  >
    {#snippet leading()}
      <Search size={14} />
    {/snippet}
  </InputField>
{/if}

{#if !demoStore.isDemoActive && (routeState.savedRoutes.length > 1 || routeState.hasSharedRoutes)}
  <div class="flex items-center justify-between gap-2 pt-0.5">
    <div class="flex min-w-0 items-center gap-1.5">
      <span class="font-mono text-[10px] text-ink-muted tabular-nums">
        {#if hasActiveFilters}
          {filteredRoutes.length} / {routeState.savedRoutes.length}
        {:else}
          {formatRoutesCount(routeState.savedRoutes.length)}
        {/if}
      </span>
      {#if routeState.hasSharedRoutes}
        <select
          bind:value={routeState.ownershipFilter}
          aria-label="Właściciel tras"
          class="h-6 rounded-sm border border-line-subtle bg-elevated/60 px-1.5 text-[10px] text-ink-secondary outline-none focus:border-accent"
        >
          {#each ownershipFilterOptions as opt (opt.value)}
            <option value={opt.value} class="bg-surface">{opt.label}</option>
          {/each}
        </select>
      {/if}
    </div>

    <div class="flex items-center gap-1">
      <SegmentedControl
        value={routeState.sortBy}
        options={sortOptions}
        size="xs"
        fullWidth={false}
        onchange={(v) => routeState.setSortBy(v)}
      />

      <Button
        variant="secondary"
        size="icon-xs"
        onclick={() => routeState.toggleSortDir()}
        title={routeState.sortDir === "desc" ? "Malejąco" : "Rosnąco"}
        aria-label={routeState.sortDir === "desc"
          ? "Zmień kierunek sortowania na rosnący"
          : "Zmień kierunek sortowania na malejący"}
        class="border-line-subtle bg-elevated/45 text-ink-muted"
      >
        {#if routeState.sortDir === "desc"}
          <ArrowDownWideNarrow size={13} />
        {:else}
          <ArrowUpNarrowWide size={13} />
        {/if}
      </Button>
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
        onEdit={() => onEditRoute(item)}
        onExportGpx={() => onExportGpx(item)}
        onOpenDetails={() => onOpenDetails(item)}
        onOpenShare={() => onOpenShare(item)}
        onRequestDelete={() => onRequestDelete(item)}
        onRequestLeave={() => onRequestLeave(item)}
        onCopyRoute={() => onCopyRoute(item)}
      />
    {/each}
  </ul>
{/if}
