<script lang="ts">
  import { getRouteParam, navigateTo } from "@/shared/navigation";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import type { ModelBoundsMm } from "../engine/scene";
  import { pickDefaultPeakMarker } from "../model/labelsAndMarkers";
  import { createStudioKeyDownHandler } from "../model/studioKeybindings";
  import type { PrintMode } from "../model/studioTypes";
  import { presetState } from "../state/presets.svelte";
  import { StudioConfigState } from "../state/studioConfig.svelte";
  import { studioExportState } from "../state/studioExport.svelte";
  import { StudioPrintPromptState } from "../state/studioPrintPrompt.svelte";
  import { StudioTerrainState } from "../state/studioTerrain.svelte";
  import StlControlsPanel from "./StlControlsPanel.svelte";
  import StlPresetBar from "./StlPresetBar.svelte";
  import StudioTopBar from "./StudioTopBar.svelte";
  import StudioViewport from "./StudioViewport.svelte";

  const routeId = $derived.by(() => {
    const id = getRouteParam("id");
    return typeof id === "string" ? id : null;
  });

  const cfg = new StudioConfigState();
  const terrain = new StudioTerrainState();
  const printPrompt = new StudioPrintPromptState();

  let viewportRef: StudioViewport | undefined = $state();
  let modelBounds = $state<ModelBoundsMm>({
    widthMm: 110,
    depthMm: 110,
    heightMm: 15,
  });
  let previewError = $state<string | null>(null);
  let isDraggingSlider = $state(false);
  let isExportingToleranceTest = $state(false);
  let isCopyingRoute = $state(false);
  let isReadOnlyRoute = $derived(routeState.activeRouteAccessRole === "viewer");

  const routeInfo = () => ({
    name: routeState.activeRouteName,
    distanceKm: routeState.distanceKm,
    ascentM: routeState.ascentM,
  });

  function handleSliderDragChange(dragging: boolean) {
    isDraggingSlider = dragging;
    if (!dragging) {
      viewportRef?.flushPendingFullBuild();
      cfg.commitHistoryNow(routeId);
    }
  }

  const handleStudioKeyDown = createStudioKeyDownHandler({
    undo: () => cfg.performUndo(),
    redo: () => cfg.performRedo(),
    cancelEscape: () => viewportRef?.cancelEscape(),
    selectViewPreset: (preset) => viewportRef?.setViewPreset(preset),
    toggleProjection: () => viewportRef?.toggleProjection(),
    toggleMeasureMode: () => viewportRef?.toggleMeasureMode(),
    toggleDimensions: () => viewportRef?.toggleDimensions(),
    toggleClipQuick: () => viewportRef?.toggleClipQuick(),
  });

  function showExportPrompt(exportMode: PrintMode) {
    if (isReadOnlyRoute) return;
    printPrompt.show({
      exportMode,
      modelBounds,
      presetName: cfg.activePreset?.name ?? null,
      sizeMm: cfg.inlayOptions.size_mm,
      studioConfig: cfg.snapshotStudioConfig(),
    });
  }

  async function downloadToleranceTest() {
    if (isExportingToleranceTest) return;
    isExportingToleranceTest = true;
    previewError = null;
    try {
      await studioExportState.downloadToleranceTest(
        cfg.cloneInlay(terrain.routePlaces, false),
      );
    } catch (err) {
      previewError =
        err instanceof Error
          ? err.message
          : "Nie udało się wygenerować testu pasowania";
    } finally {
      isExportingToleranceTest = false;
    }
  }

  async function handleCopyViewerRoute() {
    if (!routeId || isCopyingRoute) return;
    isCopyingRoute = true;
    try {
      const copied = await routeState.copyRouteToMine(routeId);
      if (copied) {
        await routeState.loadSavedRoute(copied.id);
        await navigateTo("/studio/:id", { params: { id: copied.id } });
      }
    } finally {
      isCopyingRoute = false;
    }
  }

  async function handleExportBundle() {
    const ok = await studioExportState.exportActiveRouteBundle(
      cfg.mode === "multicolor",
      cfg.cloneInlay(terrain.routePlaces),
      { ...cfg.colorOptions },
      { ...cfg.palette },
      cfg.demSource,
    );
    if (ok) showExportPrompt(cfg.mode);
  }

  async function handleExportBaseStl() {
    const ok = await studioExportState.exportActiveRouteInlayPart(
      "base",
      cfg.cloneInlay(terrain.routePlaces),
      cfg.demSource,
    );
    if (ok) showExportPrompt("inlay");
  }

  async function handleExportBase3mf() {
    const ok = await studioExportState.exportActiveRoute3mf(
      cfg.cloneInlay(terrain.routePlaces),
      { ...cfg.colorOptions },
      { ...cfg.palette },
      cfg.demSource,
    );
    if (ok) showExportPrompt("multicolor");
  }

  async function handleExportInsertStl() {
    const ok = await studioExportState.exportActiveRouteInlayPart(
      "insert",
      cfg.cloneInlay(terrain.routePlaces),
      cfg.demSource,
    );
    if (ok) showExportPrompt(cfg.mode);
  }

  $effect(() => () => {
    cfg.dispose();
    printPrompt.dispose();
  });

  $effect(() => {
    if (!presetState.loaded && !presetState.isLoading) {
      void presetState.loadPresets();
    }
  });

  $effect(() => {
    if (!routeId) return;
    if (routeState.savedRoutes.length === 0) {
      void routeState.refreshSavedRoutes();
    }
    if (routeState.activeRouteId !== routeId) {
      cfg.hydratedRouteId = null;
      void routeState.loadSavedRoute(routeId);
    }
  });

  $effect(() => {
    if (!routeId || routeState.activeRouteId !== routeId) return;
    if (cfg.hydratedRouteId === routeId) return;
    const override = routeState.pendingStudioConfigOverride;
    const saved = override ?? routeState.activeStudioConfig;
    if (override) routeState.setPendingStudioConfigOverride(null);
    cfg.hydrateForRoute(routeId, saved, routeInfo());
  });

  $effect(() => cfg.scheduleHistoryCommit(routeId, isDraggingSlider));

  $effect(() => {
    if (!cfg.inlayOptions.peak_markers.enabled) return;
    if (cfg.inlayOptions.peak_markers.points_geo.length > 0) return;
    const topPeak = pickDefaultPeakMarker(terrain.routePlaces);
    if (topPeak) cfg.inlayOptions.peak_markers.points_geo = [topPeak];
  });

  $effect(() => {
    if (!routeId || cfg.hydratedRouteId !== routeId || isReadOnlyRoute) return;
    const snap = cfg.snapshotStudioConfig();
    const serialized = JSON.stringify(snap);
    if (serialized === cfg.lastSavedJson) return;

    const controller = new AbortController();
    cfg.saveStatus = "saving";
    const timer = setTimeout(async () => {
      try {
        await studioExportState.saveStudioConfig(routeId, snap, controller.signal);
        if (!controller.signal.aborted) {
          cfg.lastSavedJson = serialized;
          cfg.saveStatus = "saved";
        }
      } catch {
        if (!controller.signal.aborted) cfg.saveStatus = "idle";
      }
    }, 800);

    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  });

  $effect(() => {
    const effectiveSquare =
      cfg.inlayOptions.square_crop ||
      cfg.inlayOptions.shape === "circle" ||
      cfg.inlayOptions.shape === "hexagon";
    return terrain.scheduleFetch(
      routeId,
      {
        marginPct: cfg.inlayOptions.margin_pct,
        rotationDeg: cfg.inlayOptions.rotation_deg,
        offsetXPct: cfg.inlayOptions.offset_x_pct,
        offsetYPct: cfg.inlayOptions.offset_y_pct,
        squareCrop: effectiveSquare,
      },
      cfg.demSource,
      () => viewportRef?.resetForRouteChange(),
    );
  });
</script>

<svelte:window onkeydown={handleStudioKeyDown} />

<div class="flex h-screen w-screen flex-col overflow-hidden bg-canvas text-ink">
  <StudioTopBar
    bind:mode={cfg.mode}
    routeName={routeState.activeRouteName}
    distanceKm={routeState.distanceKm}
    ascentM={routeState.ascentM}
    {isReadOnlyRoute}
    {isCopyingRoute}
    isExporting={studioExportState.isExporting}
    saveStatus={cfg.saveStatus}
    canUndo={cfg.history.canUndo}
    canRedo={cfg.history.canRedo}
    onCopyViewerRoute={handleCopyViewerRoute}
    onUndo={() => cfg.performUndo()}
    onRedo={() => cfg.performRedo()}
    onResetOptions={() => cfg.resetOptions(routeInfo())}
  />

  <div class="flex min-h-0 flex-1 flex-col lg:flex-row">
    <StudioViewport
      bind:this={viewportRef}
      {cfg}
      demData={terrain.demData}
      routePlaces={terrain.routePlaces}
      isLoadingDem={terrain.isLoadingDem}
      {isDraggingSlider}
      printPrompt={printPrompt.prompt}
      isLoggingPrint={printPrompt.isLogging}
      bind:modelBounds
      bind:previewError
      onConfirmLogPrint={() =>
        printPrompt.confirmLog(routeId, (msg) => (previewError = msg))}
      onDismissPrintPrompt={() => printPrompt.dismiss()}
    />

    <StlControlsPanel
      mode={cfg.mode}
      bind:inlayOptions={cfg.inlayOptions}
      bind:colorOptions={cfg.colorOptions}
      bind:palette={cfg.palette}
      bind:baseColor={cfg.baseColor}
      bind:insertColor={cfg.insertColor}
      bind:showBase={cfg.showBase}
      bind:showInsert={cfg.showInsert}
      bind:demSource={cfg.demSource}
      demSourceUsed={terrain.demData?.demSourceUsed ?? null}
      hasOsmWater={Boolean(terrain.demData?.waterMask)}
      routeCoords={routeState.routeCoords}
      routePlaces={terrain.routePlaces}
      placesIndexed={terrain.placesIndexed}
      canDownload={Boolean(routeId)}
      isExporting={studioExportState.isExporting}
      {isExportingToleranceTest}
      errorMessage={previewError ?? terrain.error ?? studioExportState.error}
      onSliderDragChange={handleSliderDragChange}
      onAutoRotate={() => cfg.autoRotateCrop(routeState.routeCoords)}
      onFillLabelFromRoute={() => cfg.fillLabelFromRoute(routeInfo())}
      onApplyPlaceLabel={(place) => cfg.applyPlaceLabel(place, routeInfo())}
      onTogglePeakMarker={(place) => cfg.togglePeakMarker(place)}
      onDownloadToleranceTest={downloadToleranceTest}
      onDownloadBundle={handleExportBundle}
      onDownloadBaseStl={handleExportBaseStl}
      onDownloadBase3mf={handleExportBase3mf}
      onDownloadInsertStl={handleExportInsertStl}
    >
      {#snippet presetBar()}
        <StlPresetBar
          presets={presetState.presets}
          activePreset={cfg.activePreset}
          currentConfig={cfg.currentPresetConfig}
          isDirty={cfg.isPresetDirty}
          isLoading={presetState.isLoading}
          isSaving={presetState.isSaving}
          error={presetState.error}
          onApplyPreset={(preset) =>
            cfg.applyPreset(preset, terrain.routePlaces, routeInfo())}
          onCreatePreset={(payload) => cfg.createPreset(payload)}
          onOverwritePreset={(id) => cfg.overwritePreset(id)}
          onUpdatePresetMeta={(id, meta) => cfg.updatePresetMeta(id, meta)}
          onDeletePreset={(id) => cfg.deletePreset(id)}
        />
      {/snippet}
    </StlControlsPanel>
  </div>
</div>
