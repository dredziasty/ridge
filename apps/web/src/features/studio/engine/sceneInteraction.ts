import * as THREE from "three";
import type { SceneMeshRig } from "./sceneMeshes";
import {
  ClipPlaneGuideHelper,
  MeasurementOverlay3D,
  type Anchor3DLabel,
  type ClipAxis,
  type Measurement3D,
  type MeasurementSummary,
  type ProbeReadout,
  type ProjectedLabel,
} from "./sceneOverlays";
import {
  buildProbeReadout,
  computeMeasurement3D,
  configureClipPlane,
  projectAnchorsToScreen,
  raycastMeshRig,
  type SurfaceHit,
} from "./sceneRaycastHelpers";

export interface InteractionCallbacks {
  onLabelsChange?: (labels: ProjectedLabel[]) => void;
  onProbeChange?: (probe: ProbeReadout | null) => void;
  onMeasurementsChange?: (
    measurements: MeasurementSummary[],
    hasPendingPoint: boolean,
  ) => void;
}

/**
 * Handles pointer raycasting, 3D point-to-point measurements, surface probe readouts,
 * cross-section clipping planes, and 3D-to-2D screen label projection.
 */
export class SceneInteractionController {
  readonly clipGuide = new ClipPlaneGuideHelper();
  readonly measureOverlay = new MeasurementOverlay3D();

  private domElement: HTMLElement;
  private meshRig: SceneMeshRig;
  private getCamera: () => THREE.PerspectiveCamera | THREE.OrthographicCamera;
  private callbacks: InteractionCallbacks;

  private clipAxis: ClipAxis = "off";
  private clipPositionMm = 0;
  private clipPlane = new THREE.Plane(new THREE.Vector3(0, -1, 0), 1000);

  private measureMode = false;
  private nextMeasurementId = 1;
  private measurements: Measurement3D[] = [];
  private pendingPointA: {
    world: THREE.Vector3;
    mm: [number, number, number];
  } | null = null;
  private hoverHit: SurfaceHit | null = null;

  private raycaster = new THREE.Raycaster();
  private pointerDownPos: { x: number; y: number } | null = null;
  private latestPointerPos: { clientX: number; clientY: number } | null = null;
  private pointerDirty = false;
  private lastLabelSignature: string | null = null;

  constructor(
    domElement: HTMLElement,
    meshRig: SceneMeshRig,
    getCamera: () => THREE.PerspectiveCamera | THREE.OrthographicCamera,
    callbacks: InteractionCallbacks,
  ) {
    this.domElement = domElement;
    this.meshRig = meshRig;
    this.getCamera = getCamera;
    this.callbacks = callbacks;

    domElement.addEventListener("pointerdown", this.handlePointerDown);
    domElement.addEventListener("pointermove", this.handlePointerMove);
    domElement.addEventListener("pointerup", this.handlePointerUp);
    domElement.addEventListener("pointerleave", this.handlePointerLeave);
  }

  invalidateLabels() {
    this.lastLabelSignature = null;
  }

  tick(isCameraDragging: boolean, viewportHeight: number) {
    if (this.measureMode && this.pointerDirty && !isCameraDragging) {
      this.pointerDirty = false;
      this.processPendingHoverRaycast();
    }
    this.measureOverlay.updatePinScales(this.getCamera(), viewportHeight);
  }

  setMeasureMode(active: boolean) {
    this.measureMode = active;
    this.domElement.style.cursor = active ? "crosshair" : "";
    if (!active) {
      this.pointerDirty = false;
      this.latestPointerPos = null;
      this.pendingPointA = null;
      this.hoverHit = null;
      this.measureOverlay.setHoverPoint(null);
      this.measureOverlay.updateDraft(null, null);
      this.callbacks.onProbeChange?.(null);
      this.notifyMeasurements();
    }
    this.lastLabelSignature = null;
  }

  cancelPendingMeasurement(): boolean {
    if (!this.pendingPointA) return false;
    this.pendingPointA = null;
    this.measureOverlay.updateDraft(null, null);
    this.lastLabelSignature = null;
    this.notifyMeasurements();
    return true;
  }

  removeMeasurement(id: number) {
    this.measurements = this.measurements.filter((m) => m.id !== id);
    this.measureOverlay.rebuildCommitted(this.measurements);
    this.lastLabelSignature = null;
    this.notifyMeasurements();
  }

  clearMeasurements() {
    this.measurements = [];
    this.pendingPointA = null;
    this.measureOverlay.rebuildCommitted([]);
    this.measureOverlay.updateDraft(null, null);
    this.lastLabelSignature = null;
    this.notifyMeasurements();
  }

  setClipping(axis: ClipAxis, positionMm: number) {
    this.clipAxis = axis;
    this.clipPositionMm = positionMm;
    this.applyClippingPlane();
  }

  applyClippingPlane() {
    const box = this.meshRig.modelBox;
    const active = this.clipAxis !== "off" && !box.isEmpty();

    if (active) {
      const worldCut = configureClipPlane(
        this.clipPlane,
        this.clipAxis,
        this.clipPositionMm,
        box,
      );
      this.clipGuide.update(this.clipAxis, worldCut, box);
    } else {
      this.clipGuide.update("off", 0, null);
    }

    this.meshRig.setClippingPlanes(
      active ? [this.clipPlane] : [],
      active ? THREE.DoubleSide : THREE.FrontSide,
    );
  }

  emitProjectedLabels(
    dimAnchors: Anchor3DLabel[],
    viewportWidth: number,
    viewportHeight: number,
  ) {
    if (!this.callbacks.onLabelsChange) return;

    const anchors: Anchor3DLabel[] = [...dimAnchors];

    for (const m of this.measurements) {
      const mid = m.aWorld.clone().add(m.bWorld).multiplyScalar(0.5);
      anchors.push({
        id: `m-${m.id}`,
        worldPos: mid,
        text: `${m.distanceMm.toFixed(1)} mm`,
        subtext: m.dzMm > 0.25 ? `ΔZ ${m.dzMm.toFixed(1)}` : undefined,
        kind: "measurement",
      });
    }

    if (this.pendingPointA && this.hoverHit) {
      const mid = this.pendingPointA.world
        .clone()
        .add(this.hoverHit.world)
        .multiplyScalar(0.5);
      const d = this.pendingPointA.world.distanceTo(this.hoverHit.world);
      anchors.push({
        id: "draft",
        worldPos: mid,
        text: `${d.toFixed(1)} mm`,
        kind: "draft",
      });
    }

    const { projected, signature } = projectAnchorsToScreen(
      anchors,
      this.getCamera(),
      viewportWidth,
      viewportHeight,
    );
    if (signature !== this.lastLabelSignature) {
      this.lastLabelSignature = signature;
      this.callbacks.onLabelsChange(projected);
    }
  }

  private handlePointerDown = (e: PointerEvent) => {
    if (!this.measureMode || e.button !== 0) {
      this.pointerDownPos = null;
      return;
    }
    this.pointerDownPos = { x: e.clientX, y: e.clientY };
  };

  private handlePointerMove = (e: PointerEvent) => {
    if (!this.measureMode) return;
    this.latestPointerPos = { clientX: e.clientX, clientY: e.clientY };
    this.pointerDirty = true;
  };

  private processPendingHoverRaycast() {
    if (!this.latestPointerPos) return;
    const hit = raycastMeshRig(
      this.domElement,
      this.latestPointerPos.clientX,
      this.latestPointerPos.clientY,
      this.getCamera(),
      this.raycaster,
      this.meshRig,
      this.clipAxis !== "off" ? this.clipPlane : null,
    );
    if (!hit) {
      if (this.hoverHit !== null) {
        this.hoverHit = null;
        this.measureOverlay.setHoverPoint(null);
        this.measureOverlay.updateDraft(this.pendingPointA?.world ?? null, null);
        this.callbacks.onProbeChange?.(null);
      }
      return;
    }

    this.hoverHit = hit;
    this.measureOverlay.setHoverPoint(hit.world);
    if (this.pendingPointA) {
      this.measureOverlay.updateDraft(this.pendingPointA.world, hit.world);
    }
    this.callbacks.onProbeChange?.(
      buildProbeReadout(hit, this.meshRig.elevMap),
    );
  }

  private handlePointerUp = (e: PointerEvent) => {
    if (!this.measureMode || e.button !== 0 || !this.pointerDownPos) return;
    const dx = e.clientX - this.pointerDownPos.x;
    const dy = e.clientY - this.pointerDownPos.y;
    this.pointerDownPos = null;

    if (Math.hypot(dx, dy) > 5) return;

    const hit = raycastMeshRig(
      this.domElement,
      e.clientX,
      e.clientY,
      this.getCamera(),
      this.raycaster,
      this.meshRig,
      this.clipAxis !== "off" ? this.clipPlane : null,
    );
    if (!hit) return;

    if (!this.pendingPointA) {
      this.pendingPointA = { world: hit.world.clone(), mm: hit.mm };
      this.measureOverlay.updateDraft(this.pendingPointA.world, hit.world);
      this.notifyMeasurements();
      return;
    }

    const measured = computeMeasurement3D(
      this.nextMeasurementId,
      this.pendingPointA,
      { world: hit.world.clone(), mm: hit.mm },
    );
    if (measured) {
      this.nextMeasurementId++;
      this.measurements.push(measured);
      this.measureOverlay.rebuildCommitted(this.measurements);
    }
    this.pendingPointA = null;
    this.measureOverlay.updateDraft(null, null);
    this.lastLabelSignature = null;
    this.notifyMeasurements();
  };

  private handlePointerLeave = () => {
    if (!this.measureMode) return;
    this.pointerDirty = false;
    this.latestPointerPos = null;
    this.hoverHit = null;
    this.measureOverlay.setHoverPoint(null);
    this.measureOverlay.updateDraft(this.pendingPointA?.world ?? null, null);
    this.callbacks.onProbeChange?.(null);
  };

  private notifyMeasurements() {
    const summaries: MeasurementSummary[] = this.measurements.map((m) => ({
      id: m.id,
      aMm: m.aMm,
      bMm: m.bMm,
      distanceMm: m.distanceMm,
      dxMm: m.dxMm,
      dyMm: m.dyMm,
      dzMm: m.dzMm,
      planarMm: m.planarMm,
      slopeDeg: m.slopeDeg,
    }));
    this.callbacks.onMeasurementsChange?.(summaries, this.pendingPointA !== null);
  }

  dispose() {
    this.domElement.removeEventListener("pointerdown", this.handlePointerDown);
    this.domElement.removeEventListener("pointermove", this.handlePointerMove);
    this.domElement.removeEventListener("pointerup", this.handlePointerUp);
    this.domElement.removeEventListener("pointerleave", this.handlePointerLeave);
    this.clipGuide.dispose();
    this.measureOverlay.dispose();
  }
}
