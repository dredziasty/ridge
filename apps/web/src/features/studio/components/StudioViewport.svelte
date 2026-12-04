<script lang="ts">
  import { untrack } from "svelte";
  import { buildStudioPreview } from "../engine/previewScheduler";
  import {
    StlPreviewScene,
    type BuildPlatePresetId,
    type CameraPreset,
    type CameraProjection,
    type ClipAxis,
    type MeasurementSummary,
    type ModelBoundsMm,
    type PreviewHudStats,
    type ProbeReadout,
    type ProjectedLabel,
  } from "../engine/scene";
  import type {
    ColorOptions,
    RouteDemData,
    RoutePlace,
  } from "../model/studioTypes";
  import type { StudioConfigState } from "../state/studioConfig.svelte";
  import type { PrintPromptData } from "../state/studioPrintPrompt.svelte";
  import StlMeasureOverlay from "./StlMeasureOverlay.svelte";
  import StlViewControls from "./StlViewControls.svelte";
  import StlViewportHud from "./StlViewportHud.svelte";
  import StudioPrintLogBanner from "./StudioPrintLogBanner.svelte";

  const DRAG_HOLD_FULL_MS = 750;
  const IDLE_FULL_MS = 180;

  let {
    cfg,
    demData,
    routePlaces,
    isLoadingDem,
    isDraggingSlider,
    printPrompt,
    isLoggingPrint,
    modelBounds = $bindable<ModelBoundsMm>({
      widthMm: 110,
      depthMm: 110,
      heightMm: 15,
    }),
    previewError = $bindable<string | null>(null),
    onConfirmLogPrint,
    onDismissPrintPrompt,
  }: {
    cfg: StudioConfigState;
    demData: RouteDemData | null;
    routePlaces: RoutePlace[];
    isLoadingDem: boolean;
    isDraggingSlider: boolean;
    printPrompt: PrintPromptData | null;
    isLoggingPrint: boolean;
    modelBounds: ModelBoundsMm;
    previewError: string | null;
    onConfirmLogPrint: () => void;
    onDismissPrintPrompt: () => void;
  } = $props();

  let viewportEl: HTMLDivElement | undefined = $state();
  let projection = $state<CameraProjection>("perspective");
  let buildPlate = $state<BuildPlatePresetId>("256");
  let fitsBuildPlate = $state(true);
  let showDimensions = $state(false);
  let measureMode = $state(false);
  let clipAxis = $state<ClipAxis>("off");
  let clipPositionMm = $state(6.0);
  let planPopoverOpen = $state(false);

  let projectedLabels = $state<ProjectedLabel[]>([]);
  let probeReadout = $state<ProbeReadout | null>(null);
  let measurements = $state<MeasurementSummary[]>([]);
  let hasPendingMeasurePoint = $state(false);
  let previewStats = $state<PreviewHudStats | null>(null);
  let currentGrooveFloorMm = $state(3.2);

  let sceneCtrl: StlPreviewScene | null = null;
  let pendingFullBuild: (() => void) | null = null;

  export function setViewPreset(preset: CameraPreset) {
    sceneCtrl?.setViewPreset(preset);
  }

  export function toggleProjection() {
    projection = projection === "perspective" ? "orthographic" : "perspective";
  }

  export function toggleMeasureMode() {
    measureMode = !measureMode;
  }

  export function toggleDimensions() {
    showDimensions = !showDimensions;
  }

  export function cancelEscape() {
    if (sceneCtrl?.cancelPendingMeasurement()) return;
    if (measureMode) {
      measureMode = false;
      return;
    }
    if (planPopoverOpen) planPopoverOpen = false;
  }

  export function toggleClipQuick() {
    if (clipAxis === "off") {
      changeClipAxis("z");
      planPopoverOpen = true;
    } else {
      changeClipAxis("off");
    }
  }

  export function resetForRouteChange() {
    previewStats = null;
    sceneCtrl?.resetFraming();
  }

  export function flushPendingFullBuild() {
    if (!pendingFullBuild) return;
    const run = pendingFullBuild;
    pendingFullBuild = null;
    run();
  }

  function changeClipAxis(next: ClipAxis) {
    clipAxis = next;
    if (next === "z") {
      clipPositionMm = Number((modelBounds.heightMm * 0.55).toFixed(1));
    } else if (next === "x") {
      clipPositionMm = Number((modelBounds.widthMm * 0.5).toFixed(1));
    } else if (next === "y") {
      clipPositionMm = Number((modelBounds.depthMm * 0.5).toFixed(1));
    }
  }

  $effect(() => {
    if (!viewportEl) return;

    sceneCtrl = new StlPreviewScene(
      viewportEl,
      {
        mode: untrack(() => cfg.mode),
        baseColor: untrack(() => cfg.baseColor),
        insertColor: untrack(() => cfg.insertColor),
        palette: untrack(() => ({ ...cfg.palette })),
        wireframe: untrack(() => cfg.wireframe),
        showBase: untrack(() => cfg.showBase),
        showInsert: untrack(() => cfg.showInsert),
        grooveFloorMm: untrack(() => currentGrooveFloorMm),
        explodeMm: untrack(() => cfg.explodeMm),
      },
      {
        onLabelsChange: (next) => (projectedLabels = next),
        onProbeChange: (next) => (probeReadout = next),
        onMeasurementsChange: (next, pending) => {
          measurements = next;
          hasPendingMeasurePoint = pending;
        },
        onBoundsChange: (bounds, fits) => {
          modelBounds = bounds;
          fitsBuildPlate = fits;
        },
      },
    );

    sceneCtrl.setProjection(untrack(() => projection));
    sceneCtrl.setBuildPlate(untrack(() => buildPlate));
    sceneCtrl.setShowDimensions(untrack(() => showDimensions));
    sceneCtrl.setMeasureMode(untrack(() => measureMode));
    sceneCtrl.setClipping(
      untrack(() => clipAxis),
      untrack(() => clipPositionMm),
    );

    return () => {
      sceneCtrl?.dispose();
      sceneCtrl = null;
    };
  });

  $effect(() => {
    sceneCtrl?.setProjection(projection);
  });
  $effect(() => {
    sceneCtrl?.setBuildPlate(buildPlate);
  });
  $effect(() => {
    sceneCtrl?.setShowDimensions(showDimensions);
  });
  $effect(() => {
    sceneCtrl?.setMeasureMode(measureMode);
  });
  $effect(() => {
    sceneCtrl?.setClipping(clipAxis, clipPositionMm);
  });

  $effect(() => {
    if (!viewportEl || !sceneCtrl) return;
    sceneCtrl.applyVisuals({
      mode: cfg.mode,
      baseColor: cfg.baseColor,
      insertColor: cfg.insertColor,
      palette: {
        terrain: cfg.palette.terrain,
        rock: cfg.palette.rock,
        water: cfg.palette.water,
        label: cfg.palette.label,
      },
      wireframe: cfg.wireframe,
      showBase: cfg.showBase,
      showInsert: cfg.showInsert,
      grooveFloorMm: currentGrooveFloorMm,
      explodeMm: cfg.explodeMm,
    });
  });

  $effect(() => {
    if (!demData) return;

    const activeMode = cfg.mode;
    const snap = cfg.cloneInlay(routePlaces);
    const colorSnap: ColorOptions | null =
      activeMode === "multicolor" ? { ...cfg.colorOptions } : null;

    let cancelled = false;
    let fullTimer: ReturnType<typeof setTimeout> | null = null;

    const runBuild = async (quality: "draft" | "full") => {
      if (!sceneCtrl) return;
      try {
        const result = await buildStudioPreview(
          activeMode,
          snap,
          colorSnap,
          quality,
          untrack(() => cfg.explodeMm),
          sceneCtrl,
          () => cancelled || !sceneCtrl,
        );
        if (!result || cancelled) return;
        currentGrooveFloorMm = result.grooveFloorMm;
        previewStats = result.stats;
        previewError = null;
      } catch (err) {
        if (!cancelled) {
          previewError =
            err instanceof Error
              ? err.message
              : "Błąd generowania podglądu WASM";
        }
      }
    };

    const triggerFull = () => {
      if (fullTimer !== null) {
        clearTimeout(fullTimer);
        fullTimer = null;
      }
      if (pendingFullBuild === triggerFull) pendingFullBuild = null;
      if (!cancelled) void runBuild("full");
    };

    pendingFullBuild = triggerFull;
    void runBuild("draft");
    fullTimer = setTimeout(
      triggerFull,
      isDraggingSlider ? DRAG_HOLD_FULL_MS : IDLE_FULL_MS,
    );

    return () => {
      cancelled = true;
      if (fullTimer !== null) clearTimeout(fullTimer);
      if (pendingFullBuild === triggerFull) pendingFullBuild = null;
    };
  });
</script>

<div class="relative min-h-[45vh] min-w-0 flex-1 bg-canvas">
  <div bind:this={viewportEl} class="h-full w-full"></div>
  <StlMeasureOverlay
    labels={projectedLabels}
    probe={probeReadout}
    {measureMode}
    hasPendingPoint={hasPendingMeasurePoint}
    {measurements}
    onRemoveMeasurement={(id) => sceneCtrl?.removeMeasurement(id)}
    onClearMeasurements={() => sceneCtrl?.clearMeasurements()}
    onCloseMeasureMode={() => (measureMode = false)}
  />
  <StlViewControls
    bind:projection
    bind:buildPlate
    {fitsBuildPlate}
    bind:clipAxis
    bind:clipPositionMm
    bind:planOpen={planPopoverOpen}
    {isLoadingDem}
    {modelBounds}
    onSelectView={(preset) => sceneCtrl?.setViewPreset(preset)}
    onChangeClipAxis={changeClipAxis}
  />
  <StlViewportHud
    stats={previewStats}
    grooveFloorMm={currentGrooveFloorMm}
    demSourceUsed={demData?.demSourceUsed ?? null}
    bind:explodeMm={cfg.explodeMm}
    bind:wireframe={cfg.wireframe}
    bind:measureMode
    bind:showDimensions
    measurementsCount={measurements.length}
    {clipAxis}
    {buildPlate}
    {fitsBuildPlate}
    onResetCamera={() => sceneCtrl?.setViewPreset("iso")}
    onToggleClip={toggleClipQuick}
  />

  {#if printPrompt}
    <StudioPrintLogBanner
      prompt={printPrompt}
      isLogging={isLoggingPrint}
      onConfirm={onConfirmLogPrint}
      onDismiss={onDismissPrintPrompt}
    />
  {/if}
</div>
