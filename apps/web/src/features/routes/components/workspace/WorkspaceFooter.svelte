<script lang="ts">
  import { Box, Download, PenLine, Printer, Share2, X } from "@lucide/svelte";
  import { formatDuration } from "@/shared/geo/elevation";
  import { preloadRoute } from "@/shared/navigation";
  import { ActionMenu, Button, type ActionMenuItem } from "@/shared/ui";
  import { formatTripDate } from "@/features/photos/model/photoTypes";
  import { routeState } from "../../state/routes.svelte";

  let {
    compact = false,
    onOpenStudio,
    onEditActive,
    onShareActive,
    onOpenDetailsActive,
  }: {
    compact?: boolean;
    onOpenStudio: () => void;
    onEditActive: () => void;
    onShareActive: () => void;
    onOpenDetailsActive: () => void;
  } = $props();

  let activeRouteFooterMenuItems = $derived.by<ActionMenuItem[]>(() => {
    const items: ActionMenuItem[] = [];

    if (routeState.canEditActiveRoute) {
      items.push({
        id: "edit",
        label: routeState.isEditingSaved
          ? "Edycja przebiegu (aktywna)"
          : "Edytuj przebieg trasy",
        icon: PenLine,
        tone: routeState.isEditingSaved ? "accent" : "default",
        onclick: onEditActive,
      });
    }

    if (routeState.activeRouteAccessRole === "owner") {
      items.push({
        id: "share",
        label: "Udostępnij znajomym",
        icon: Share2,
        onclick: onShareActive,
      });
    }

    items.push({
      id: "gpx",
      label: "Eksportuj do GPX",
      icon: Download,
      onclick: () => routeState.exportCurrentGpx(),
    });

    items.push({
      id: "prints",
      label: "Tagi i dziennik wydruków",
      icon: Printer,
      onclick: onOpenDetailsActive,
    });

    return items;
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
          items={activeRouteFooterMenuItems}
          preferredSide="top"
          label="Więcej akcji dla wybranej trasy"
          triggerClass="h-7 w-7"
        />
        <button
          type="button"
          onclick={() => routeState.clearRoute()}
          title="Odznacz trasę (Esc)"
          aria-label="Odznacz trasę"
          class="flex h-7 w-7 shrink-0 items-center justify-center rounded-sm text-ink-secondary hover:bg-elevated hover:text-ink cursor-pointer"
        >
          <X size={14} />
        </button>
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
    <span>Podgląd 3D i eksport magnesu</span>
  </Button>
</footer>
