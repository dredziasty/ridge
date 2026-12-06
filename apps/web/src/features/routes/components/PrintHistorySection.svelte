<script lang="ts">
  import {
    Box,
    Calendar,
    LoaderCircle,
    Plus,
    Printer,
    Trash2,
  } from "@lucide/svelte";
  import { subscribeRealtime } from "@/shared/api/realtimeClient";
  import { Badge, Button } from "@/shared/ui";
  import type { StudioConfig } from "@/features/studio/model/studioTypes";
  import type { RoutePrintEntry } from "../api/routesApi";
  import { routeState } from "../state/routes.svelte";

  let {
    routeId,
    canEdit,
    plannedForPrint = $bindable(false),
    isSavingPrint = $bindable(false),
    onOpenStudioWithConfig,
  }: {
    routeId: string;
    canEdit: boolean;
    plannedForPrint: boolean;
    isSavingPrint: boolean;
    onOpenStudioWithConfig: (
      routeId: string,
      config?: StudioConfig | null,
    ) => void;
  } = $props();

  let prints = $state<RoutePrintEntry[]>([]);
  let isLoadingPrints = $state(false);
  let showAddPrint = $state(false);
  let printLabel = $state("");
  let printMode = $state<"inlay" | "multicolor">("inlay");
  let printDimensions = $state("");
  let printNotes = $state("");
  let clearPlannedOnLog = $state(true);
  let deletingPrintId = $state<string | null>(null);
  let loadedId: string | null = null;

  $effect(() => {
    const id = routeId;
    if (loadedId !== id) {
      loadedId = id;
      showAddPrint = false;
      printLabel = "";
      printMode = "inlay";
      printDimensions = "";
      printNotes = "";
      clearPlannedOnLog = true;
      void refreshPrints(id);
    }

    return subscribeRealtime((frame) => {
      if (
        (frame.type === "route_changed" &&
          frame.route_id === id &&
          frame.kind === "prints") ||
        frame.type === "reconnected" ||
        frame.type === "resync"
      ) {
        void refreshPrints(id, true);
      }
    });
  });

  async function refreshPrints(id: string, silent = false) {
    if (!silent) isLoadingPrints = true;
    try {
      prints = await routeState.fetchPrints(id);
    } catch (err) {
      console.error("Błąd pobierania dziennika wydruków:", err);
      if (!silent) prints = [];
    } finally {
      if (!silent) isLoadingPrints = false;
    }
  }

  async function submitNewPrint(e: SubmitEvent) {
    e.preventDefault();
    if (isSavingPrint || !printLabel.trim()) return;

    isSavingPrint = true;
    try {
      await routeState.logRoutePrint(routeId, {
        label: printLabel.trim(),
        mode: printMode,
        dimensions_mm: printDimensions.trim() || null,
        notes: printNotes.trim(),
        clear_planned: clearPlannedOnLog,
      });
      if (clearPlannedOnLog) plannedForPrint = false;
      printLabel = "";
      printDimensions = "";
      printNotes = "";
      showAddPrint = false;
      await refreshPrints(routeId, true);
    } catch (err) {
      console.error("Błąd zapisu wydruku:", err);
    } finally {
      isSavingPrint = false;
    }
  }

  async function removePrint(printId: string) {
    if (deletingPrintId) return;
    deletingPrintId = printId;
    try {
      await routeState.deletePrintEntry(routeId, printId);
      prints = prints.filter((p) => p.id !== printId);
    } catch (err) {
      console.error("Błąd usuwania wydruku:", err);
    } finally {
      deletingPrintId = null;
    }
  }

  function formatDate(iso: string): string {
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return iso;
    return d.toLocaleDateString("pl-PL", {
      day: "2-digit",
      month: "short",
      year: "numeric",
    });
  }
</script>

<section class="flex flex-col gap-2.5 border-t border-line-subtle pt-3">
  <div class="flex items-center justify-between gap-2">
    <div class="flex items-center gap-1.5">
      <Printer size={14} class="text-accent" />
      <span class="text-xs font-semibold text-ink">
        Dziennik wydruków ({prints.length})
      </span>
    </div>
    {#if canEdit}
      <Button
        size="sm"
        variant="secondary"
        onclick={() => (showAddPrint = !showAddPrint)}
      >
        <Plus size={12} />
        <span>{showAddPrint ? "Ukryj" : "Dodaj wydruk"}</span>
      </Button>
    {/if}
  </div>

  {#if showAddPrint}
    <form
      onsubmit={submitNewPrint}
      class="flex flex-col gap-2 rounded-md border border-line bg-elevated/60 p-2.5"
    >
      <input
        type="text"
        bind:value={printLabel}
        placeholder="Opis wydruku (np. Magnes 110 mm PLA, Prezent dla mamy)..."
        required
        class="h-8 rounded-sm border border-line bg-surface px-2 text-xs text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
      <div class="grid grid-cols-2 gap-2">
        <select
          bind:value={printMode}
          class="h-8 rounded-sm border border-line bg-surface px-2 text-xs text-ink outline-none focus:border-accent"
        >
          <option value="inlay">Jednokolorowy (STL)</option>
          <option value="multicolor">Wielokolorowy (3MF)</option>
        </select>
        <input
          type="text"
          bind:value={printDimensions}
          placeholder="Wymiary (np. 110×84 mm)"
          class="h-8 rounded-sm border border-line bg-surface px-2 text-xs text-ink placeholder:text-ink-muted outline-none focus:border-accent"
        />
      </div>
      <input
        type="text"
        bind:value={printNotes}
        placeholder="Notatka (filament, dysza, luz...)"
        class="h-8 rounded-sm border border-line bg-surface px-2 text-xs text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
      {#if plannedForPrint}
        <label
          class="flex items-center gap-2 text-[11px] text-ink-secondary cursor-pointer"
        >
          <input
            type="checkbox"
            bind:checked={clearPlannedOnLog}
            class="accent-accent"
          />
          <span>Odznacz „Do wydruku” po zapisaniu</span>
        </label>
      {/if}
      <div class="flex justify-end gap-1.5">
        <Button
          type="button"
          size="sm"
          variant="ghost"
          onclick={() => (showAddPrint = false)}
        >
          Anuluj
        </Button>
        <Button
          type="submit"
          size="sm"
          variant="primary"
          disabled={isSavingPrint || !printLabel.trim()}
        >
          {isSavingPrint ? "Zapisywanie..." : "Dodaj wpis"}
        </Button>
      </div>
    </form>
  {/if}

  {#if isLoadingPrints}
    <div
      class="flex items-center justify-center gap-2 py-4 text-xs text-ink-muted"
    >
      <LoaderCircle size={14} class="animate-spin text-accent" />
      <span>Wczytywanie historii wydruków...</span>
    </div>
  {:else if prints.length === 0}
    <p
      class="m-0 rounded-md border border-dashed border-line px-3 py-4 text-center text-xs text-ink-muted"
    >
      Brak zapisanych wydruków. Dodaj wpis ręcznie lub po eksporcie modelu w
      Studiu 3D.
    </p>
  {:else}
    <ul
      class="m-0 flex max-h-52 list-none flex-col gap-1.5 overflow-y-auto p-0"
    >
      {#each prints as entry (entry.id)}
        <li
          class="flex items-start justify-between gap-2 rounded-md border border-line-subtle bg-elevated/45 px-2.5 py-2"
        >
          <div class="min-w-0 flex-1">
            <div class="flex flex-wrap items-center gap-1.5">
              <strong class="truncate text-xs font-semibold text-ink">
                {entry.label}
              </strong>
              <Badge tone={entry.mode === "multicolor" ? "accent" : "neutral"}>
                {entry.mode === "multicolor" ? "3MF" : "STL"}
              </Badge>
              {#if entry.dimensions_mm}
                <span class="font-mono text-[10px] text-ink-muted tabular-nums">
                  {entry.dimensions_mm}
                </span>
              {/if}
            </div>
            <div
              class="mt-0.5 flex flex-wrap items-center gap-2 text-[10px] text-ink-muted"
            >
              <span class="inline-flex items-center gap-1">
                <Calendar size={10} />
                {formatDate(entry.printed_at)}
              </span>
              {#if entry.preset_name}
                <span>· {entry.preset_name}</span>
              {/if}
            </div>
            {#if entry.notes}
              <p class="m-0 mt-1 text-[11px] text-ink-secondary">
                {entry.notes}
              </p>
            {/if}
          </div>

          <div class="flex shrink-0 items-center gap-1">
            {#if entry.studio_config}
              <button
                type="button"
                title="Otwórz tę konfigurację w Studiu 3D"
                onclick={() => onOpenStudioWithConfig(routeId, entry.studio_config)}
                class="flex h-7 w-7 items-center justify-center rounded-sm text-ink-muted hover:bg-hover hover:text-accent cursor-pointer"
              >
                <Box size={14} />
              </button>
            {/if}
            {#if canEdit}
              <button
                type="button"
                title="Usuń wpis wydruku"
                disabled={deletingPrintId === entry.id}
                onclick={() => void removePrint(entry.id)}
                class="flex h-7 w-7 items-center justify-center rounded-sm text-ink-muted hover:bg-danger-soft hover:text-danger cursor-pointer"
              >
                <Trash2 size={13} />
              </button>
            {/if}
          </div>
        </li>
      {/each}
    </ul>
  {/if}
</section>
