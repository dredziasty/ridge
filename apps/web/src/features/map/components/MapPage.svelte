<script lang="ts">
  import { untrack } from "svelte";
  import { MapPin, Mountain, PanelLeftOpen, Upload, X } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import PhotoActivityTray from "@/features/photos/components/PhotoActivityTray.svelte";
  import PhotoLightboxModal from "@/features/photos/components/PhotoLightboxModal.svelte";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import ElevationProfileBar from "@/features/routes/components/ElevationProfileBar.svelte";
  import MapWorkspacePanel from "@/features/routes/components/MapWorkspacePanel.svelte";
  import type { WorkspaceTab } from "@/features/routes/components/workspace/WorkspaceHeader.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { mapState } from "../state/map.svelte";
  import DrawDock from "./DrawDock.svelte";
  import MapControls from "./MapControls.svelte";
  import MapView from "./MapView.svelte";
  import PlaceSearchBar from "./PlaceSearchBar.svelte";

  let activeTab = $state<WorkspaceTab>("routes");
  let routeName = $state("");
  let panelCollapsed = $state(false);
  let dragDepth = $state(0);

  $effect(() => {
    const id = routeState.activeRouteId;
    untrack(() => {
      void photoState.loadForRoute(id);
    });
  });

  $effect(() => {
    if (!routeState.canEditActiveRoute && photoState.pinningPhotoId !== null) {
      photoState.cancelPinning();
    }
  });

  $effect(() => {
    const shouldDraw =
      activeTab === "plan" &&
      (!routeState.activeRouteId || routeState.isEditingSaved);
    mapState.isDrawing = shouldDraw;
  });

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
    }
  }

  function handleKeyDown(e: KeyboardEvent) {
    const target = e.target as HTMLElement | null;
    const isTyping =
      target?.tagName === "INPUT" ||
      target?.tagName === "TEXTAREA" ||
      target?.tagName === "SELECT";

    if (e.key === "Escape" && !isTyping && !document.querySelector("dialog[open]")) {
      if (photoState.selectedPhotoId !== null) {
        photoState.closeLightbox();
        return;
      }
      if (photoState.pinningPhotoId !== null) {
        photoState.cancelPinning();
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
      if (activeTab === "plan" && panelCollapsed) {
        panelCollapsed = false;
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
    const files = Array.from(e.dataTransfer?.files ?? []);
    const gpxFile = files.find((f) => f.name.toLowerCase().endsWith(".gpx"));
    if (gpxFile) {
      await handleImportFile(gpxFile);
      return;
    }
    const imageFiles = files.filter((f) =>
      /\.(jpe?g|png|webp)$/i.test(f.name) ||
      f.type === "image/jpeg" ||
      f.type === "image/png" ||
      f.type === "image/webp",
    );
    if (
      imageFiles.length > 0 &&
      routeState.activeRouteId &&
      routeState.canEditActiveRoute
    ) {
      photoState.enqueueUploads(routeState.activeRouteId, imageFiles);
      activeTab = "routes";
      panelCollapsed = false;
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
    <MapControls>
      {#snippet toolbarExtra()}
        <PhotoActivityTray />
      {/snippet}
    </MapControls>
    <ElevationProfileBar {panelCollapsed} />
    <DrawDock
      visible={panelCollapsed}
      onDone={() => (panelCollapsed = false)}
    />
    <PhotoLightboxModal />

    {#if photoState.pinningPhoto}
      <div
        class="pointer-events-auto absolute top-3 left-1/2 z-30 flex -translate-x-1/2 items-center gap-2 rounded-md border border-accent/60 bg-surface/95 px-3.5 py-2 text-xs text-ink shadow-panel backdrop-blur-md"
      >
        <MapPin size={14} class="shrink-0 text-accent" />
        <span>
          Kliknij na mapie, aby przypiąć zdjęcie
          <strong class="font-medium">
            {photoState.pinningPhoto.original_filename || ""}
          </strong>
          · Esc anuluje
        </span>
        <button
          type="button"
          onclick={() => photoState.cancelPinning()}
          aria-label="Anuluj przypinanie zdjęcia"
          class="ml-1 flex h-5 w-5 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
        >
          <X size={13} />
        </button>
      </div>
    {/if}
  {:else}
    <div
      class="flex h-full w-full items-center justify-center text-sm text-ink-muted"
    >
      Ładowanie mapy...
    </div>
  {/if}

  {#if routeState.remoteGeometryConflict || routeState.syncNotice || routeState.actionError}
    <div
      class="pointer-events-none absolute top-[60px] right-3 z-18 flex w-[min(22rem,calc(100vw-24px))] flex-col items-end gap-2"
    >
      {#if routeState.remoteGeometryConflict}
        <div
          role="status"
          class="pointer-events-auto flex w-full flex-col gap-2 rounded-md border border-amber-500/45 bg-surface/95 px-3 py-2.5 text-xs text-ink shadow-panel backdrop-blur-md"
        >
          <span class="leading-relaxed">
            Trasa została zmieniona w innej sesji. Twoje niezapisane zmiany są bezpieczne.
          </span>
          <div class="flex items-center justify-end gap-1.5">
            <button
              type="button"
              onclick={() => void routeState.reloadConflictingRoute()}
              class="cursor-pointer rounded-sm bg-accent px-2.5 py-1 text-[11px] font-semibold text-canvas hover:brightness-110"
            >
              Wczytaj nową wersję
            </button>
            <button
              type="button"
              onclick={() => routeState.dismissGeometryConflict()}
              class="cursor-pointer rounded-sm border border-line bg-elevated px-2 py-1 text-[11px] text-ink-secondary hover:text-ink"
            >
              Zostaw moje
            </button>
          </div>
        </div>
      {/if}

      {#if routeState.syncNotice}
        <div
          role="status"
          class="pointer-events-auto flex w-full items-start gap-2 rounded-md border border-info/40 bg-surface/95 px-3 py-2 text-xs text-info shadow-panel backdrop-blur-md"
        >
          <span class="flex-1 leading-relaxed">{routeState.syncNotice}</span>
          <button
            type="button"
            onclick={() => routeState.dismissSyncNotice()}
            aria-label="Zamknij powiadomienie synchronizacji"
            class="shrink-0 cursor-pointer rounded-sm p-0.5 text-info/80 hover:bg-info-soft hover:text-info"
          >
            <X size={14} />
          </button>
        </div>
      {/if}

      {#if routeState.actionError}
        <div
          role="alert"
          class="pointer-events-auto flex w-full items-start gap-2 rounded-md border border-danger/40 bg-surface/95 px-3 py-2 text-xs text-danger shadow-panel backdrop-blur-md"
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
    </div>
  {/if}

  {#if dragDepth > 0}
    <div
      class="pointer-events-none absolute inset-3 z-50 flex items-center justify-center rounded-lg border-2 border-dashed border-accent bg-canvas/80 backdrop-blur-sm"
    >
      <div class="flex flex-col items-center gap-2 text-ink">
        <Upload size={28} class="text-accent" />
        <span class="text-sm font-semibold">
          {routeState.activeRouteId && routeState.canEditActiveRoute
            ? "Upuść plik GPX lub zdjęcia z wycieczki"
            : "Upuść plik GPX, aby zaimportować trasę"}
        </span>
      </div>
    </div>
  {/if}
</main>
