<script lang="ts">
  import { Box, X } from "@lucide/svelte";
  import { formatDuration } from "@/shared/geo/elevation";
  import { preloadRoute } from "@/shared/navigation";
  import { ActionMenu, Button } from "@/shared/ui";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { formatTripDate } from "@/features/photos/model/photoTypes";
  import type { RouteSummary } from "../../api/routesApi";
  import { buildRouteMenuItems } from "../../lib/routeMenuItems";
  import { routeState } from "../../state/routes.svelte";

  let {
    compact = false,
    copying = false,
    onOpenStudio,
    onEditActive,
    onShareActive,
    onOpenDetailsActive,
    onRequestDelete,
    onRequestLeave,
    onCopyRoute,
  }: {
    compact?: boolean;
    copying?: boolean;
    onOpenStudio: () => void;
    onEditActive: () => void;
    onShareActive: () => void;
    onOpenDetailsActive: () => void;
    onRequestDelete: (item: RouteSummary) => void;
    onRequestLeave: (item: RouteSummary) => void;
    onCopyRoute: (item: RouteSummary) => void;
  } = $props();

  let item = $derived(routeState.activeRouteSummary);

  let menuItems = $derived.by(() => {
    if (!item) return [];
    return buildRouteMenuItems(item, {
      demoMode: demoStore.isDemoActive,
      isEditingActive: routeState.isEditingSaved,
      copying,
      onEdit: onEditActive,
      onOpenDetails: onOpenDetailsActive,
      onOpenShare: onShareActive,
      onExportGpx: () => routeState.exportCurrentGpx(),
      onRequestDelete: () => onRequestDelete(item),
      onCopyRoute: () => onCopyRoute(item),
      onRequestLeave: () => onRequestLeave(item),
    });
  });
</script>

<footer
  class="flex flex-col gap-2 border-t border-line-subtle bg-surface/70 px-3.5 py-3"
>
  {#if !compact}
    <div class="flex items-center justify-between gap-2">
      <div class="min-w-0">
        <p class="m-0 truncate text-xs font-semibold text-ink">
          {routeState.activeRouteName ?? "Wybrana trasa"}
        </p>
        <p
          class="m-0 truncate whitespace-nowrap font-mono text-[11px] text-ink-muted tabular-nums"
        >
          {routeState.distanceKm.toFixed(2)} km
          {#if routeState.ascentM !== null}
            · ↗ {Math.round(routeState.ascentM)} m
          {/if}
          {#if routeState.estimatedMinutes !== null}
            · {formatDuration(routeState.estimatedMinutes)}
          {/if}
          {#if routeState.activeRouteSummary?.trip_date}
            · {formatTripDate(routeState.activeRouteSummary.trip_date)}
          {/if}
        </p>
      </div>
      <div class="flex shrink-0 items-center gap-0.5">
        <ActionMenu
          items={menuItems}
          preferredSide="top"
          label="Akcje dla wybranej trasy"
          triggerClass="h-7 w-7"
        />
        <Button
          variant="ghost"
          size="icon-sm"
          onclick={() => routeState.clearRoute()}
          title="Odznacz trasę (Esc)"
          aria-label="Odznacz trasę"
        >
          <X size={14} />
        </Button>
      </div>
    </div>
  {/if}

  <Button
    variant="primary"
    fullWidth
    onclick={onOpenStudio}
    onpointerenter={() => void preloadRoute("/studio/:id")}
  >
    <Box size={15} />
    <span>Studio 3D</span>
  </Button>
</footer>
