<script lang="ts">
  import {
    ArrowLeftRight,
    Check,
    Copy,
    Download,
    LoaderCircle,
    PenLine,
    Repeat,
    RotateCcw,
    Scissors,
    Undo2,
    Upload,
    X,
  } from "@lucide/svelte";
  import { formatDuration } from "@/shared/geo/elevation";
  import { Button, ColorSwatches, StatTile, Switch } from "@/shared/ui";
  import { mapState } from "@/features/map/state/map.svelte";
  import { ROUTE_COLORS, routeState } from "../../state/routes.svelte";

  let {
    routeName = $bindable(""),
    onRequestImport,
    onSavedEdited,
  }: {
    routeName: string;
    onRequestImport: () => void;
    onSavedEdited: () => void;
  } = $props();

  let hasUnsavedRoute = $derived(
    routeState.routeCoords.length >= 2 && !routeState.activeRouteId,
  );

  async function handleSave(e: SubmitEvent) {
    e.preventDefault();
    if (!hasUnsavedRoute || routeState.isRouting || routeState.isSaving) return;
    await routeState.saveCurrentRoute(routeName);
    routeName = "";
    mapState.isDrawing = false;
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

{#if routeState.isEditingSaved}
  <div
    class="flex flex-col gap-2 rounded-md border border-accent/50 bg-accent-soft/50 px-3 py-2.5"
  >
    <div class="flex items-center justify-between gap-2">
      <div class="flex min-w-0 items-center gap-1.5">
        <PenLine size={13} class="shrink-0 text-accent" />
        <span class="truncate text-xs font-semibold text-ink">
          Edycja: {routeState.activeRouteName ?? "Zapisana trasa"}
        </span>
      </div>
      <button
        type="button"
        onclick={() => routeState.cancelEditingSavedRoute()}
        title="Anuluj edycję"
        class="flex h-6 w-6 shrink-0 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
      >
        <X size={13} />
      </button>
    </div>
    <p class="m-0 text-[11px] leading-snug text-ink-secondary">
      Punkty na mapie są odblokowane. Zapis zaktualizuje geometrię i profil bez
      utraty ustawień Studia 3D.
    </p>
  </div>
{/if}

<div
  class={[
    "rounded-md border px-3 py-2.5 transition-colors",
    mapState.isDrawing
      ? "border-accent/50 bg-accent-soft/50"
      : "border-line-subtle bg-elevated/50",
  ]}
>
  <Switch
    label="Rysowanie na mapie"
    description={mapState.isDrawing
      ? "Klikaj na mapie, aby dodawać punkty"
      : "Włącz, aby wyznaczyć trasę kliknięciami"}
    bind:checked={mapState.isDrawing}
  />
</div>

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
    label="Czas szac."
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
    Kolor linii na mapie
  </span>
  <ColorSwatches
    bind:value={routeState.routeColor}
    options={ROUTE_COLORS}
    allowCustom
  />
</div>

<div class="grid grid-cols-3 gap-1.5">
  <Button
    size="sm"
    variant="secondary"
    onclick={() => routeState.undoPoint()}
    disabled={routeState.waypoints.length === 0 || routeState.isRouting}
  >
    <Undo2 size={13} />
    <span>Cofnij</span>
  </Button>
  <Button
    size="sm"
    variant="secondary"
    onclick={() => routeState.clearRoute()}
    disabled={routeState.waypoints.length === 0 &&
      routeState.routeCoords.length === 0}
  >
    <RotateCcw size={13} />
    <span>Wyczyść</span>
  </Button>
  <Button size="sm" variant="secondary" onclick={onRequestImport}>
    <Upload size={13} />
    <span>Import</span>
  </Button>
</div>

<div class="grid grid-cols-3 gap-1.5">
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
    active={routeState.trimRangeM !== null}
    onclick={() =>
      routeState.trimRangeM ? routeState.cancelTrim() : routeState.startTrim()}
    disabled={routeState.routeCoords.length < 2 ||
      routeState.totalReferenceDistanceM < 40 ||
      routeState.isRouting}
    title="Przytnij początek i koniec śladu"
  >
    <Scissors size={13} />
    <span>Przytnij</span>
  </Button>
</div>

<Button
  size="sm"
  variant="ghost"
  fullWidth
  onclick={() => routeState.exportCurrentGpx(routeName)}
  disabled={routeState.routeCoords.length < 2}
  title="Pobierz trasę jako plik GPX"
>
  <Download size={13} />
  <span>Eksportuj jako GPX</span>
</Button>

<p class="m-0 text-[11px] leading-snug text-ink-muted">
  {#if routeState.canEditWaypoints}
    Przeciągnij punkt na mapie, aby zmienić trasę · PPM na punkt usuwa ·
    Shift+klik na linii dodaje punkt.
  {:else}
    Kliknij „Edytuj trasę” poniżej, aby odblokować punkty kontrolne lub przyciąć
    ślad.
  {/if}
</p>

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
      <span>{routeState.isSaving ? "Zapisywanie..." : "Zapisz zmiany"}</span>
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
        <span>Jako kopię</span>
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
    <span
      class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
    >
      Zapisz trasę
    </span>
    <div class="flex gap-1.5">
      <input
        type="text"
        bind:value={routeName}
        placeholder={routeState.activeRouteId
          ? "Trasa już zapisana"
          : "Nazwa trasy..."}
        disabled={!hasUnsavedRoute || routeState.isSaving}
        class="h-9 min-w-0 flex-1 rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent disabled:opacity-45 disabled:cursor-not-allowed"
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
