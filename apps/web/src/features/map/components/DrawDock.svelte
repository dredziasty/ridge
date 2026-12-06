<script lang="ts">
  import {
    ArrowLeftRight,
    Check,
    LoaderCircle,
    RotateCcw,
    Undo2,
  } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { mapState } from "../state/map.svelte";

  let {
    visible = false,
    onDone,
  }: {
    visible?: boolean;
    onDone?: () => void;
  } = $props();
</script>

{#if mapState.isDrawing && visible}
  <div
    class="pointer-events-auto absolute bottom-3 left-1/2 z-20 flex -translate-x-1/2 items-center gap-2 rounded-md border border-accent/40 bg-glass px-3 py-1.5 shadow-popover backdrop-blur-md"
  >
    <div class="flex items-center gap-2 border-r border-line-subtle pr-2">
      <div class="flex h-3.5 w-3.5 shrink-0 items-center justify-center">
        {#if routeState.isRouting}
          <LoaderCircle size={13} class="animate-spin text-accent" />
        {:else}
          <span class="h-2 w-2 rounded-full bg-accent animate-pulse"></span>
        {/if}
      </div>
      <div class="flex flex-col leading-tight">
        <span class="text-xs font-semibold text-ink">
          {routeState.isEditingSaved ? "Edycja trasy" : "Tryb rysowania"}
        </span>
        <span class="font-mono text-[11px] text-ink-muted tabular-nums">
          {routeState.waypoints.length} pkt · {routeState.distanceKm.toFixed(2)}
          km
        </span>
      </div>
    </div>

    <Button
      size="sm"
      variant="ghost"
      onclick={() => routeState.undoPoint()}
      disabled={routeState.waypoints.length === 0 || routeState.isRouting}
      title="Cofnij ostatni punkt (Ctrl+Z)"
    >
      <Undo2 size={14} />
      <span>Cofnij</span>
    </Button>

    <Button
      size="sm"
      variant="ghost"
      onclick={() => routeState.reverseRoute()}
      disabled={routeState.routeCoords.length < 2 || routeState.isRouting}
      title="Odwróć kierunek trasy"
    >
      <ArrowLeftRight size={14} />
      <span class="hidden sm:inline">Odwróć</span>
    </Button>

    <Button
      size="sm"
      variant="ghost"
      onclick={() => routeState.clearRoute()}
      disabled={routeState.waypoints.length === 0 &&
        routeState.routeCoords.length === 0}
      title="Wyczyść trasę"
    >
      <RotateCcw size={14} />
      <span>Wyczyść</span>
    </Button>

    <Button
      size="sm"
      variant="primary"
      onclick={() => (onDone ? onDone() : (mapState.isDrawing = false))}
      title="Pokaż panel zapisu"
    >
      <Check size={14} />
      <span>Gotowe</span>
    </Button>
  </div>
{/if}
