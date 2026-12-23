<script lang="ts">
  import { untrack } from "svelte";
  import { MapPin, PanelLeftOpen, Upload, X } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Button, RidgeLogo } from "@/shared/ui";
  import DemoBanner from "@/features/demo/components/DemoBanner.svelte";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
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
    if (demoStore.isDemoActive) return;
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

  async function openStudio() {
    let id = routeState.activeRouteId;
    if (!id && demoStore.isDemoActive && routeState.routeCoords.length >= 2) {
      await routeState.saveCurrentRoute(routeName || "Własna trasa");
      routeName = "";
      id = routeState.activeRouteId;
    }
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
      !demoStore.isDemoActive &&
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
        <Button
          variant="glass"
          size="lg"
          onclick={() => (panelCollapsed = false)}
          title="Rozwiń panel"
          aria-label="Rozwiń panel tras"
          class="pointer-events-auto shrink-0 text-sm font-semibold"
        >
          <RidgeLogo variant="mark" size={16} />
          <span>Ridge</span>
          <PanelLeftOpen size={15} class="text-ink-muted" />
        </Button>
      {:else}
        <div class="hidden w-[336px] shrink-0 md:block" aria-hidden="true"></div>
      {/if}
      {#if demoStore.isDemoActive}
        <DemoBanner class={panelCollapsed ? "" : "hidden md:inline-flex"} />
      {:else}
        <PlaceSearchBar class={panelCollapsed ? "" : "hidden md:block"} />
      {/if}
    </div>
    <MapControls>
      {#snippet toolbarExtra()}
        {#if !demoStore.isDemoActive}
          <PhotoActivityTray />
        {/if}
      {/snippet}
    </MapControls>
    <ElevationProfileBar {panelCollapsed} />
    <DrawDock
      visible={panelCollapsed}
      onDone={() => (panelCollapsed = false)}
    />
    {#if !demoStore.isDemoActive}
      <PhotoLightboxModal />
    {/if}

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
        <Button
          variant="ghost"
          size="icon-xs"
          onclick={() => photoState.cancelPinning()}
          aria-label="Anuluj przypinanie zdjęcia"
          class="ml-1 text-ink-muted"
        >
          <X size={13} />
        </Button>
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
          class="pointer-events-auto flex w-full flex-col gap-2 rounded-md border border-warning/45 bg-surface/95 px-3 py-2.5 text-xs text-ink shadow-panel backdrop-blur-md"
        >
          <span class="leading-relaxed">
            Trasa została zmieniona w innej sesji. Twoje niezapisane zmiany są bezpieczne.
          </span>
          <div class="flex items-center justify-end gap-1.5">
            <Button
              variant="primary"
              size="xs"
              onclick={() => void routeState.reloadConflictingRoute()}
            >
              Wczytaj nową wersję
            </Button>
            <Button
              variant="secondary"
              size="xs"
              onclick={() => routeState.dismissGeometryConflict()}
            >
              Zostaw moje
            </Button>
          </div>
        </div>
      {/if}

      {#if routeState.syncNotice}
        <div
          role="status"
          class="pointer-events-auto flex w-full items-start gap-2 rounded-md border border-info/40 bg-surface/95 px-3 py-2 text-xs text-info shadow-panel backdrop-blur-md"
        >
          <span class="flex-1 leading-relaxed">{routeState.syncNotice}</span>
          <Button
            variant="ghost"
            size="icon-xs"
            onclick={() => routeState.dismissSyncNotice()}
            aria-label="Zamknij powiadomienie synchronizacji"
            class="text-info/80 hover:bg-info-soft hover:text-info"
          >
            <X size={14} />
          </Button>
        </div>
      {/if}

      {#if routeState.actionError}
        <div
          role="alert"
          class="pointer-events-auto flex w-full items-start gap-2 rounded-md border border-danger/40 bg-surface/95 px-3 py-2 text-xs text-danger shadow-panel backdrop-blur-md"
        >
          <span class="flex-1 leading-relaxed">{routeState.actionError}</span>
          <Button
            variant="danger-ghost"
            size="icon-xs"
            onclick={() => routeState.clearActionError()}
            aria-label="Zamknij komunikat błędu"
            class="text-danger/80"
          >
            <X size={14} />
          </Button>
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
          {!demoStore.isDemoActive &&
          routeState.activeRouteId &&
          routeState.canEditActiveRoute
            ? "Upuść plik GPX lub zdjęcia z wycieczki"
            : "Upuść plik GPX, aby zaimportować trasę"}
        </span>
      </div>
    </div>
  {/if}
</main>
