<script lang="ts">
  import { Mountain, PanelLeftOpen, Upload, X } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import ElevationProfileBar from "@/features/routes/components/ElevationProfileBar.svelte";
  import MapWorkspacePanel from "@/features/routes/components/MapWorkspacePanel.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { mapState } from "../state/map.svelte";
  import DrawDock from "./DrawDock.svelte";
  import MapControls from "./MapControls.svelte";
  import MapView from "./MapView.svelte";
  import PlaceSearchBar from "./PlaceSearchBar.svelte";

  let activeTab = $state<"routes" | "plan">("routes");
  let routeName = $state("");
  let panelCollapsed = $state(false);
  let dragDepth = $state(0);

  function openStudio() {
    const id = routeState.activeRouteId;
    if (!id) return;
    mapState.isDrawing = false;
    void navigateTo("/studio/:id", { params: { id } });
  }

  async function handleImportFile(file: File) {
    const importedName = await routeState.importGpxFile(file);
    if (importedName !== null) {
      routeName = importedName;
      activeTab = "plan";
      panelCollapsed = false;
      mapState.isDrawing = false;
    }
  }

  function handleKeyDown(e: KeyboardEvent) {
    const target = e.target as HTMLElement | null;
    const isTyping =
      target?.tagName === "INPUT" ||
      target?.tagName === "TEXTAREA" ||
      target?.tagName === "SELECT";

    if (e.key === "Escape" && !isTyping && !document.querySelector("dialog[open]")) {
      if (mapState.isDrawing) {
        mapState.isDrawing = false;
        return;
      }
      if (routeState.trimRangeM !== null) {
        routeState.cancelTrim();
        return;
      }
      if (routeState.isEditingSaved) {
        routeState.cancelEditingSavedRoute();
        return;
      }
      if (routeState.activeRouteId !== null) {
        routeState.clearRoute();
        return;
      }
    }

    if (
      (e.ctrlKey || e.metaKey) &&
      e.key.toLowerCase() === "z" &&
      mapState.isDrawing &&
      !isTyping
    ) {
      e.preventDefault();
      routeState.undoPoint();
    }
  }

  function handleDragEnter(e: DragEvent) {
    if (!e.dataTransfer?.types.includes("Files")) return;
    e.preventDefault();
    dragDepth += 1;
  }

  function handleDragOver(e: DragEvent) {
    if (!e.dataTransfer?.types.includes("Files")) return;
    e.preventDefault();
  }

  function handleDragLeave() {
    if (dragDepth > 0) dragDepth -= 1;
  }

  async function handleDrop(e: DragEvent) {
    e.preventDefault();
    dragDepth = 0;
    const file = Array.from(e.dataTransfer?.files ?? []).find((f) =>
      f.name.toLowerCase().endsWith(".gpx"),
    );
    if (file) {
      await handleImportFile(file);
    }
  }
</script>

<svelte:window onkeydown={handleKeyDown} />

<main
  class="relative h-screen w-screen overflow-hidden bg-canvas"
  ondragenter={handleDragEnter}
  ondragover={handleDragOver}
  ondragleave={handleDragLeave}
  ondrop={handleDrop}
>
  {#if mapState.mapConfig}
    <MapView />
    <MapWorkspacePanel
      bind:activeTab
      bind:routeName
      bind:collapsed={panelCollapsed}
      onOpenStudio={openStudio}
      onImportFile={handleImportFile}
    />
    <div
      class="pointer-events-none absolute top-3 left-3 z-20 flex items-start gap-2"
    >
      {#if panelCollapsed}
        <button
          type="button"
          onclick={() => (panelCollapsed = false)}
          title="Rozwiń panel"
          aria-label="Rozwiń panel tras"
          class="pointer-events-auto inline-flex h-10 shrink-0 items-center gap-2 rounded-md border border-line bg-glass px-3 text-sm font-semibold text-ink shadow-panel backdrop-blur-md transition-colors hover:bg-elevated cursor-pointer"
        >
          <Mountain size={16} class="text-accent" />
          <span>Ridge</span>
          <PanelLeftOpen size={15} class="text-ink-muted" />
        </button>
      {:else}
        <div class="hidden w-[336px] shrink-0 md:block" aria-hidden="true"></div>
      {/if}
      <PlaceSearchBar class={panelCollapsed ? "" : "hidden md:block"} />
    </div>
    <MapControls />
    <ElevationProfileBar {panelCollapsed} />
    <DrawDock />
  {:else}
    <div
      class="flex h-full w-full items-center justify-center text-sm text-ink-muted"
    >
      Ładowanie konfiguracji mapy...
    </div>
  {/if}

  {#if routeState.actionError}
    <div
      role="alert"
      class="pointer-events-auto absolute top-3 right-3 z-40 flex max-w-sm items-start gap-2 rounded-md border border-danger/40 bg-surface/95 px-3 py-2 text-xs text-danger shadow-panel backdrop-blur-md"
    >
      <span class="flex-1 leading-relaxed">{routeState.actionError}</span>
      <button
        type="button"
        onclick={() => routeState.clearActionError()}
        aria-label="Zamknij komunikat błędu"
        class="shrink-0 cursor-pointer rounded-sm p-0.5 text-danger/80 hover:bg-danger-soft hover:text-danger"
      >
        <X size={14} />
      </button>
    </div>
  {/if}

  {#if dragDepth > 0}
    <div
      class="pointer-events-none absolute inset-3 z-50 flex items-center justify-center rounded-lg border-2 border-dashed border-accent bg-canvas/80 backdrop-blur-sm"
    >
      <div class="flex flex-col items-center gap-2 text-ink">
        <Upload size={28} class="text-accent" />
        <span class="text-sm font-semibold">
          Upuść plik GPX, aby zaimportować trasę
        </span>
      </div>
    </div>
  {/if}
</main>
