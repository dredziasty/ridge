<script lang="ts">
  import { ArrowLeft, Calendar, Printer, Tag, Users } from "@lucide/svelte";
  import { formatDuration } from "@/shared/geo/elevation";
  import { ActionMenu } from "@/shared/ui";
  import RouteJournalTab from "@/features/photos/components/RouteJournalTab.svelte";
  import { formatTripDate } from "@/features/photos/model/photoTypes";
  import type { RouteSummary } from "../../api/routesApi";
  import { buildRouteMenuItems } from "../../lib/routeMenuItems";
  import { routeState } from "../../state/routes.svelte";

  let {
    copying,
    onBack,
    onEditActive,
    onOpenDetails,
    onOpenShare,
    onRequestDelete,
    onRequestLeave,
    onCopyRoute,
  }: {
    copying: boolean;
    onBack: () => void;
    onEditActive: () => void;
    onOpenDetails: (item: RouteSummary) => void;
    onOpenShare: (item: RouteSummary) => void;
    onRequestDelete: (item: RouteSummary) => void;
    onRequestLeave: (item: RouteSummary) => void;
    onCopyRoute: (item: RouteSummary) => void;
  } = $props();

  let item = $derived(routeState.activeRouteSummary);

  let menuItems = $derived.by(() => {
    if (!item) return [];
    return buildRouteMenuItems(item, {
      isEditingActive: routeState.isEditingSaved,
      copying,
      onEdit: onEditActive,
      onOpenDetails: () => onOpenDetails(item),
      onOpenShare: () => onOpenShare(item),
      onExportGpx: () => routeState.exportCurrentGpx(),
      onRequestDelete: () => onRequestDelete(item),
      onCopyRoute: () => onCopyRoute(item),
      onRequestLeave: () => onRequestLeave(item),
    });
  });
</script>

<div class="flex flex-col gap-3">
  <!-- Pasek powrotu i menu akcji -->
  <div class="flex items-center justify-between gap-2">
    <button
      type="button"
      onclick={onBack}
      class="inline-flex h-7 items-center gap-1.5 rounded-sm px-1.5 text-xs font-medium text-ink-secondary transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
    >
      <ArrowLeft size={14} />
      <span>Wszystkie trasy</span>
    </button>

    <ActionMenu
      items={menuItems}
      label="Akcje dla wybranej trasy"
      triggerClass="h-7 w-7"
    />
  </div>

  <!-- Nagłówek i statystyki aktywnej trasy -->
  <div
    class="flex flex-col gap-2 rounded-md border border-line-subtle bg-elevated/45 px-3 py-2.5"
  >
    <h2 class="m-0 text-sm leading-snug font-semibold text-ink">
      {routeState.activeRouteName ?? "Wybrana trasa"}
    </h2>

    <div
      class="flex flex-wrap items-center gap-x-2.5 gap-y-1 font-mono text-[11px] text-ink-secondary tabular-nums"
    >
      <span>{routeState.distanceKm.toFixed(2)} km</span>
      {#if routeState.ascentM !== null}
        <span>↗ {Math.round(routeState.ascentM)} m</span>
      {/if}
      {#if routeState.descentM !== null}
        <span>↘ {Math.round(routeState.descentM)} m</span>
      {/if}
      {#if routeState.estimatedMinutes !== null}
        <span>{formatDuration(routeState.estimatedMinutes)}</span>
      {/if}
    </div>

    {#if item && (item.trip_date || item.access_role !== "owner" || item.shared_with_count > 0 || item.print_count > 0 || item.planned_for_print || item.tags.length > 0)}
      <div class="flex flex-wrap items-center gap-1 pt-0.5">
        {#if item.trip_date}
          <button
            type="button"
            onclick={() => onOpenDetails(item)}
            title="Data wycieczki"
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-line-subtle bg-surface/65 px-1.5 font-mono text-[10px] leading-none text-ink-secondary tabular-nums hover:border-line hover:text-ink cursor-pointer"
          >
            <Calendar size={9} class="text-ink-muted" />
            <span>{formatTripDate(item.trip_date)}</span>
          </button>
        {/if}
        {#if item.access_role !== "owner"}
          <span
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-1.5 text-[10px] leading-none font-medium text-info"
          >
            <Users size={9} />
            <span>
              {item.owner_display_name || item.owner_username}
              {item.access_role === "viewer" ? " · podgląd" : ""}
            </span>
          </span>
        {:else if item.shared_with_count > 0}
          <button
            type="button"
            onclick={() => onOpenShare(item)}
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-1.5 text-[10px] leading-none font-medium text-info hover:brightness-110 cursor-pointer"
          >
            <Users size={9} />
            <span>Wspólna ({item.shared_with_count})</span>
          </button>
        {/if}
        {#if item.print_count > 0}
          <button
            type="button"
            onclick={() => onOpenDetails(item)}
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-emerald-500/35 bg-emerald-500/15 px-1.5 text-[10px] leading-none font-medium text-emerald-400 hover:bg-emerald-500/25 cursor-pointer"
          >
            <Printer size={10} />
            <span>
              Wydrukowano{item.print_count > 1 ? ` ×${item.print_count}` : ""}
            </span>
          </button>
        {/if}
        {#if item.planned_for_print}
          {#if routeState.canEditActiveRoute}
            <button
              type="button"
              onclick={() => void routeState.togglePlannedForPrint(item.id)}
              title="Odznacz „Do wydruku”"
              class="inline-flex h-5 items-center rounded-sm border border-amber-500/35 bg-amber-500/15 px-1.5 text-[10px] leading-none font-medium text-amber-300 hover:bg-amber-500/25 cursor-pointer"
            >
              Do wydruku
            </button>
          {:else}
            <span
              class="inline-flex h-5 items-center rounded-sm border border-amber-500/35 bg-amber-500/15 px-1.5 text-[10px] leading-none font-medium text-amber-300"
            >
              Do wydruku
            </span>
          {/if}
        {/if}
        {#each item.tags as tag (tag)}
          <span
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-line-subtle bg-surface/65 px-1.5 text-[10px] leading-none text-ink-secondary"
          >
            <Tag size={9} class="text-ink-muted" />
            <span>{tag}</span>
          </span>
        {/each}
      </div>
    {/if}
  </div>

  <RouteJournalTab />
</div>
