<script lang="ts">
  import {
    ArrowLeftRight,
    Box,
    Check,
    Copy,
    Download,
    LoaderCircle,
    PenLine,
    Plus,
    Repeat,
    RotateCcw,
    Undo2,
    X,
  } from "@lucide/svelte";
  import { formatDuration } from "@/shared/geo/elevation";
  import { preloadRoute } from "@/shared/navigation";
  import { Button, ColorSwatches, InputField, StatTile } from "@/shared/ui";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { mapState } from "@/features/map/state/map.svelte";
  import { ROUTE_COLORS, routeState } from "../../state/routes.svelte";

  let {
    routeName = $bindable(""),
    onStartNewRoute,
    onEditActive,
    onSavedEdited,
    onOpenStudio,
  }: {
    routeName: string;
    onStartNewRoute: () => void;
    onEditActive: () => void;
    onSavedEdited: () => void;
    onOpenStudio?: () => void;
  } = $props();

  let hasUnsavedRoute = $derived(
    routeState.routeCoords.length >= 2 && !routeState.activeRouteId,
  );
  let isViewingSaved = $derived(
    routeState.activeRouteId !== null && !routeState.isEditingSaved,
  );

  async function handleSave(e: SubmitEvent) {
    e.preventDefault();
    if (!hasUnsavedRoute || routeState.isRouting || routeState.isSaving) return;
    await routeState.saveCurrentRoute(routeName);
    routeName = "";
  }

  async function handleSaveEdited() {
    const ok = await routeState.saveEditedRoute();
    if (ok) onSavedEdited();
  }

  async function handleSaveAsCopy() {
    const ok = await routeState.saveEditedAsCopy(
      `${routeState.activeRouteName ?? "Trasa"} (kopia)`,
    );
    if (ok) onSavedEdited();
  }
</script>

{#if isViewingSaved}
  <div
    class="flex flex-col gap-3 rounded-md border border-line-subtle bg-elevated/45 p-3"
  >
    <div class="flex flex-col gap-0.5">
      <span
        class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
      >
        Aktywna trasa
      </span>
      <p class="m-0 truncate text-sm font-semibold text-ink">
        {routeState.activeRouteName ?? "Zapisana trasa"}
      </p>
    </div>

    <div class="flex flex-col gap-1.5">
      {#if routeState.canEditActiveRoute}
        <Button size="sm" variant="primary" fullWidth onclick={onEditActive}>
          <PenLine size={13} />
          <span>Edytuj przebieg</span>
        </Button>
      {/if}
      <Button size="sm" variant="secondary" fullWidth onclick={onStartNewRoute}>
        <Plus size={13} />
        <span>Nowa trasa</span>
      </Button>
    </div>
  </div>
{:else}
  {#if routeState.isEditingSaved}
    <div
      class="flex items-center justify-between gap-2 rounded-md border border-accent/50 bg-accent-soft/50 px-3 py-2"
    >
      <div class="flex min-w-0 items-center gap-1.5">
        <PenLine size={13} class="shrink-0 text-accent" />
        <span class="truncate text-xs font-semibold text-ink">
          Edycja: {routeState.activeRouteName ?? "Zapisana trasa"}
        </span>
      </div>
      <Button
        variant="ghost"
        size="icon-xs"
        onclick={() => routeState.cancelEditingSavedRoute()}
        title="Anuluj edycję"
        aria-label="Anuluj edycję"
        class="text-ink-muted"
      >
        <X size={13} />
      </Button>
    </div>
  {/if}

  <div class="grid grid-cols-2 gap-2">
    <div class="relative">
      <StatTile
        label="Dystans"
        value={`${routeState.distanceKm.toFixed(2)} km`}
      />
      <LoaderCircle
        size={13}
        aria-hidden="true"
        class={[
          "pointer-events-none absolute top-2 right-2 text-accent transition-opacity duration-150",
          routeState.isRouting ? "animate-spin opacity-100" : "opacity-0",
        ]}
      />
    </div>
    <StatTile
      label="Czas"
      value={routeState.estimatedMinutes === null
        ? "—"
        : formatDuration(routeState.estimatedMinutes)}
      sublabel={routeState.gotPoints !== null
        ? `${routeState.gotPoints} pkt GOT`
        : undefined}
    />
    <StatTile
      label="Podejście"
      value={routeState.ascentM === null
        ? "—"
        : `↗ ${Math.round(routeState.ascentM)} m`}
    />
    <StatTile
      label="Zejście"
      value={routeState.descentM === null
        ? "—"
        : `↘ ${Math.round(routeState.descentM)} m`}
    />
  </div>

  <div class="flex flex-col gap-2">
    <span
      class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
    >
      Kolor planowanej trasy
    </span>
    <ColorSwatches
      bind:value={
        () => mapState.planningRouteColor,
        (v) => mapState.setPlanningRouteColor(v)
      }
      options={ROUTE_COLORS}
      allowCustom
    />
  </div>

  <div class="grid grid-cols-2 gap-1.5">
    <Button
      size="sm"
      variant="secondary"
      onclick={() => routeState.undoPoint()}
      disabled={routeState.waypoints.length === 0 || routeState.isRouting}
      title="Cofnij ostatni punkt (Ctrl+Z)"
    >
      <Undo2 size={13} />
      <span>Cofnij</span>
    </Button>
    <Button
      size="sm"
      variant="secondary"
      onclick={() => routeState.reverseRoute()}
      disabled={routeState.routeCoords.length < 2 || routeState.isRouting}
      title="Odwróć kierunek trasy"
    >
      <ArrowLeftRight size={13} />
      <span>Odwróć</span>
    </Button>
    <Button
      size="sm"
      variant="secondary"
      onclick={() => routeState.makeOutAndBack()}
      disabled={routeState.routeCoords.length < 2 || routeState.isRouting}
      title="Dodaj powrót tą samą trasą"
    >
      <Repeat size={13} />
      <span>Powrót</span>
    </Button>
    <Button
      size="sm"
      variant="secondary"
      onclick={() => routeState.clearRoute()}
      disabled={routeState.waypoints.length === 0 &&
        routeState.routeCoords.length === 0}
      title="Wyczyść punkty"
    >
      <RotateCcw size={13} />
      <span>Wyczyść</span>
    </Button>
  </div>

  {#if hasUnsavedRoute}
    {#if demoStore.isDemoActive && onOpenStudio}
      <Button
        size="sm"
        variant="primary"
        fullWidth
        onclick={onOpenStudio}
        onpointerenter={() => void preloadRoute("/studio/:id")}
        disabled={routeState.isRouting || routeState.isSaving}
      >
        <Box size={14} />
        <span>Otwórz w Studio 3D</span>
      </Button>
    {/if}
    <Button
      size="sm"
      variant="ghost"
      fullWidth
      onclick={() => routeState.exportCurrentGpx(routeName)}
    >
      <Download size={13} />
      <span>Eksportuj GPX</span>
    </Button>
  {/if}

  {#if routeState.isEditingSaved}
    <div class="flex flex-col gap-2 border-t border-line-subtle pt-3">
      <Button
        variant="primary"
        fullWidth
        onclick={handleSaveEdited}
        disabled={routeState.routeCoords.length < 2 ||
          routeState.isSaving ||
          routeState.isRouting}
      >
        <Check size={14} />
        <span>{routeState.isSaving ? "Zapisywanie..." : "Zapisz"}</span>
      </Button>
      <div class="grid grid-cols-2 gap-1.5">
        <Button
          size="sm"
          variant="secondary"
          onclick={handleSaveAsCopy}
          disabled={routeState.routeCoords.length < 2 ||
            routeState.isSaving ||
            routeState.isRouting}
        >
          <Copy size={13} />
          <span>Zapisz kopię</span>
        </Button>
        <Button
          size="sm"
          variant="ghost"
          onclick={() => routeState.cancelEditingSavedRoute()}
          disabled={routeState.isSaving}
        >
          <X size={13} />
          <span>Anuluj</span>
        </Button>
      </div>
    </div>
  {:else}
    <form
      class="flex flex-col gap-2 border-t border-line-subtle pt-3"
      onsubmit={handleSave}
    >
      <div class="flex gap-1.5">
        <InputField
          bind:value={routeName}
          placeholder="Nazwa trasy..."
          aria-label="Nazwa trasy"
          disabled={!hasUnsavedRoute || routeState.isSaving}
          class="min-w-0 flex-1"
        />
        <Button
          type="submit"
          variant="primary"
          disabled={!hasUnsavedRoute ||
            routeState.isSaving ||
            routeState.isRouting}
        >
          {routeState.isSaving ? "..." : "Zapisz"}
        </Button>
      </div>
    </form>
  {/if}
{/if}
