import * as THREE from "three";
import type { DfmMetrics } from "./dfm";
import { SceneCameraController } from "./sceneCamera";
import {
  SceneInteractionController,
  type InteractionCallbacks,
} from "./sceneInteraction";
import { SceneMeshRig, type SceneVisualState } from "./sceneMeshes";
import {
  BuildPlateHelper,
  DimensionGuidesHelper,
  type BuildPlatePresetId,
  type CameraPreset,
  type CameraProjection,
  type ClipAxis,
  type MeasurementSummary,
  type ModelBoundsMm,
  type ProbeReadout,
  type ProjectedLabel,
} from "./sceneOverlays";
import type {
  InlayPreviewData,
  MultiColorInlayPreviewData,
} from "./wasm";

export type {
  BuildPlatePresetId,
  CameraPreset,
  CameraProjection,
  ClipAxis,
  MeasurementSummary,
  ModelBoundsMm,
  ProbeReadout,
  ProjectedLabel,
  SceneVisualState,
};

export interface PreviewHudStats {
  widthMm: number;
  depthMm: number;
  heightMm: number;
  minElevationM: number;
  maxElevationM: number;
  totalTriangles: number;
  elapsedMs: number;
  insertHeightMm: number;
  baseVolumeMm3: number;
  insertVolumeMm3: number;
  dfm: DfmMetrics;
}

export interface SceneCallbacks extends InteractionCallbacks {
  onBoundsChange?: (bounds: ModelBoundsMm, fitsBuildPlate: boolean) => void;
}

export class StlPreviewScene {
  private container: HTMLDivElement;
  private renderer: THREE.WebGLRenderer;
  private scene: THREE.Scene;
  private cameraCtrl: SceneCameraController;
  private meshRig: SceneMeshRig;
  private interaction: SceneInteractionController;

  private buildPlate: BuildPlateHelper;
  private dimGuides: DimensionGuidesHelper;

  private resizeObserver: ResizeObserver;
  private rafId = 0;
  private callbacks: SceneCallbacks;
  private hasFramed = false;

  constructor(
    container: HTMLDivElement,
    initial: SceneVisualState,
    callbacks: SceneCallbacks = {},
  ) {
    this.container = container;
    this.callbacks = callbacks;

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color("#18181b");

    const width = Math.max(container.clientWidth, 1);
    const height = Math.max(container.clientHeight, 1);

    this.renderer = new THREE.WebGLRenderer({ antialias: true });
    this.renderer.localClippingEnabled = true;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    this.renderer.setSize(width, height);
    container.replaceChildren(this.renderer.domElement);

    this.cameraCtrl = new SceneCameraController(
      this.renderer.domElement,
      width,
      height,
    );

    this.buildPlate = new BuildPlateHelper("256");
    this.scene.add(this.buildPlate.group);

    this.dimGuides = new DimensionGuidesHelper();
    this.scene.add(this.dimGuides.group);

    this.scene.add(new THREE.HemisphereLight("#f4f4f5", "#3f3f46", 0.95));

    const keyLight = new THREE.DirectionalLight("#ffffff", 1.3);
    keyLight.position.set(180, 260, 140);
    this.scene.add(keyLight);

    const bottomFill = new THREE.DirectionalLight("#e4e4e7", 0.55);
    bottomFill.position.set(-140, -180, -120);
    this.scene.add(bottomFill);

    this.meshRig = new SceneMeshRig(initial);
    this.scene.add(this.meshRig.modelGroup);

    this.interaction = new SceneInteractionController(
      this.renderer.domElement,
      this.meshRig,
      () => this.cameraCtrl.activeCamera,
      callbacks,
    );
    this.scene.add(this.interaction.clipGuide.group);
    this.scene.add(this.interaction.measureOverlay.group);

    this.applyVisuals(initial);

    this.resizeObserver = new ResizeObserver(() => {
      const w = container.clientWidth;
      const h = container.clientHeight;
      if (w <= 0 || h <= 0) return;
      this.cameraCtrl.resize(w, h);
      this.renderer.setSize(w, h);
      this.interaction.invalidateLabels();
    });
    this.resizeObserver.observe(container);

    const loop = (now: number) => {
      this.rafId = requestAnimationFrame(loop);
      this.cameraCtrl.stepAnimation(now);
      this.cameraCtrl.controls.update();
      this.interaction.tick(
        this.cameraCtrl.isDragging,
        this.container.clientHeight,
      );
      this.renderer.render(this.scene, this.cameraCtrl.activeCamera);
      this.interaction.emitProjectedLabels(
        this.dimGuides.getAnchors(),
        this.container.clientWidth,
        this.container.clientHeight,
      );
    };
    this.rafId = requestAnimationFrame(loop);
  }

  setMeasureMode(active: boolean) {
    this.interaction.setMeasureMode(active);
  }

  cancelPendingMeasurement(): boolean {
    return this.interaction.cancelPendingMeasurement();
  }

  removeMeasurement(id: number) {
    this.interaction.removeMeasurement(id);
  }

  clearMeasurements() {
    this.interaction.clearMeasurements();
  }

  setShowDimensions(visible: boolean) {
    this.dimGuides.setVisible(visible);
    this.interaction.invalidateLabels();
  }

  setBuildPlate(preset: BuildPlatePresetId) {
    this.buildPlate.setPreset(preset);
    this.recomputeBoundsAndFit();
  }

  setClipping(axis: ClipAxis, positionMm: number) {
    this.interaction.setClipping(axis, positionMm);
  }

  setProjection(next: CameraProjection) {
    const changed = this.cameraCtrl.setProjection(
      next,
      this.container.clientWidth,
      this.container.clientHeight,
    );
    if (changed) {
      this.interaction.invalidateLabels();
    }
  }

  setViewPreset(preset: CameraPreset) {
    this.cameraCtrl.setViewPreset(
      preset,
      this.meshRig.modelBox,
      this.meshRig.previewWidthMm,
      this.meshRig.previewDepthMm,
    );
  }

  applyVisuals(v: SceneVisualState) {
    this.meshRig.applyVisuals(v);
    this.recomputeBoundsAndFit();
  }

  private recomputeBoundsAndFit() {
    const { fullBox, baseBox } = this.meshRig.recomputeBounds();

    this.dimGuides.updateFromBox(fullBox.isEmpty() ? null : fullBox);
    this.interaction.applyClippingPlane();

    const size = new THREE.Vector3();
    if (!fullBox.isEmpty()) {
      fullBox.getSize(size);
    }

    const bedSize = this.buildPlate.sizeMm;
    const baseSize = new THREE.Vector3();
    if (!baseBox.isEmpty()) baseBox.getSize(baseSize);
    else baseSize.copy(size);

    const fits =
      bedSize <= 0 ||
      (baseSize.x <= bedSize + 0.05 && baseSize.z <= bedSize + 0.05);
    this.buildPlate.setExceeds(!fits);

    if (!fullBox.isEmpty()) {
      this.callbacks.onBoundsChange?.(
        {
          widthMm: size.x,
          depthMm: size.z,
          heightMm: size.y,
        },
        fits,
      );
    }

    this.interaction.invalidateLabels();
  }

  setSingleInlay(
    preview: InlayPreviewData,
    explodeMm: number,
    effectiveBaseMm = 5.0,
  ) {
    this.meshRig.setSingleInlay(preview, explodeMm, effectiveBaseMm);
    this.recomputeBoundsAndFit();

    if (!this.hasFramed) {
      this.frameCamera(preview.widthMm, preview.depthMm, preview.heightMm);
      this.hasFramed = true;
    }
  }

  setMultiColorInlay(
    preview: MultiColorInlayPreviewData,
    explodeMm: number,
    effectiveBaseMm = 5.0,
  ) {
    this.meshRig.setMultiColorInlay(preview, explodeMm, effectiveBaseMm);
    this.recomputeBoundsAndFit();

    if (!this.hasFramed) {
      this.frameCamera(preview.widthMm, preview.depthMm, preview.heightMm);
      this.hasFramed = true;
    }
  }

  resetFraming() {
    this.hasFramed = false;
  }

  frameCamera(widthMm: number, depthMm: number, heightMm: number) {
    this.cameraCtrl.frameCamera(widthMm, depthMm, heightMm);
    this.interaction.invalidateLabels();
  }

  dispose() {
    cancelAnimationFrame(this.rafId);
    this.resizeObserver.disconnect();
    this.buildPlate.dispose();
    this.dimGuides.dispose();
    this.interaction.dispose();
    this.meshRig.dispose();
    this.cameraCtrl.dispose();
    this.renderer.dispose();
  }
}
