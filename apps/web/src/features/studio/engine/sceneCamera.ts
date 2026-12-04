import * as THREE from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";
import type { CameraPreset, CameraProjection } from "./sceneOverlays";

interface CameraAnim {
  startTime: number;
  durationMs: number;
  startPos: THREE.Vector3;
  endPos: THREE.Vector3;
  startTarget: THREE.Vector3;
  endTarget: THREE.Vector3;
  startZoom: number;
  endZoom: number;
}

const PERSP_FOV = 42;

/**
 * Manages perspective/orthographic cameras, OrbitControls, smooth preset animations,
 * and automatic framing for the 3D STL studio viewport.
 */
export class SceneCameraController {
  readonly perspCamera: THREE.PerspectiveCamera;
  readonly orthoCamera: THREE.OrthographicCamera;
  activeCamera: THREE.PerspectiveCamera | THREE.OrthographicCamera;
  projection: CameraProjection = "perspective";
  readonly controls: OrbitControls;
  isDragging = false;

  private cameraAnim: CameraAnim | null = null;

  constructor(domElement: HTMLElement, width: number, height: number) {
    const aspect = width / height;

    this.perspCamera = new THREE.PerspectiveCamera(PERSP_FOV, aspect, 0.5, 3000);
    this.perspCamera.position.set(120, 130, 150);

    const halfH = 90;
    this.orthoCamera = new THREE.OrthographicCamera(
      -halfH * aspect,
      halfH * aspect,
      halfH,
      -halfH,
      -2000,
      4000,
    );
    this.orthoCamera.position.copy(this.perspCamera.position);
    this.activeCamera = this.perspCamera;

    this.controls = new OrbitControls(this.activeCamera, domElement);
    this.controls.enableDamping = true;
    this.controls.dampingFactor = 0.08;
    this.controls.maxPolarAngle = Math.PI * 0.999;
    this.controls.minDistance = 18;
    this.controls.maxDistance = 1200;
    this.controls.addEventListener("start", () => {
      this.cameraAnim = null;
      this.isDragging = true;
    });
    this.controls.addEventListener("end", () => {
      this.isDragging = false;
    });
  }

  resize(width: number, height: number) {
    const nextAspect = width / height;
    this.perspCamera.aspect = nextAspect;
    this.perspCamera.updateProjectionMatrix();

    const orthoHalfH = (this.orthoCamera.top - this.orthoCamera.bottom) * 0.5;
    this.orthoCamera.left = -orthoHalfH * nextAspect;
    this.orthoCamera.right = orthoHalfH * nextAspect;
    this.orthoCamera.updateProjectionMatrix();
  }

  setProjection(next: CameraProjection, width: number, height: number): boolean {
    if (this.projection === next) return false;
    this.cameraAnim = null;

    const target = this.controls.target.clone();
    const pos = this.activeCamera.position.clone();
    const dir = pos.clone().sub(target);
    const dist = Math.max(10, dir.length());
    const aspect = Math.max(width, 1) / Math.max(height, 1);
    const tanHalfFov = Math.tan(THREE.MathUtils.degToRad(PERSP_FOV * 0.5));

    if (next === "orthographic") {
      const halfH = dist * tanHalfFov;
      this.orthoCamera.left = -halfH * aspect;
      this.orthoCamera.right = halfH * aspect;
      this.orthoCamera.top = halfH;
      this.orthoCamera.bottom = -halfH;
      this.orthoCamera.zoom = 1;
      this.orthoCamera.position.copy(pos);
      this.orthoCamera.up.copy(this.perspCamera.up);
      this.orthoCamera.lookAt(target);
      this.orthoCamera.updateProjectionMatrix();
      this.activeCamera = this.orthoCamera;
    } else {
      const orthoHalfH =
        ((this.orthoCamera.top - this.orthoCamera.bottom) * 0.5) /
        Math.max(this.orthoCamera.zoom, 0.05);
      const nextDist = Math.max(18, Math.min(1200, orthoHalfH / tanHalfFov));
      const unitDir = dir.normalize();
      this.perspCamera.position
        .copy(target)
        .addScaledVector(unitDir, nextDist);
      this.perspCamera.up.copy(this.orthoCamera.up);
      this.perspCamera.lookAt(target);
      this.perspCamera.updateProjectionMatrix();
      this.activeCamera = this.perspCamera;
    }

    this.projection = next;
    this.controls.object = this.activeCamera;
    this.controls.target.copy(target);
    this.controls.update();
    return true;
  }

  setViewPreset(
    preset: CameraPreset,
    modelBox: THREE.Box3,
    previewWidthMm: number,
    previewDepthMm: number,
  ) {
    const size = new THREE.Vector3();
    const center = new THREE.Vector3();
    if (!modelBox.isEmpty()) {
      modelBox.getSize(size);
      modelBox.getCenter(center);
    } else {
      size.set(previewWidthMm, 18, previewDepthMm);
      center.set(0, 6, 0);
    }

    const maxSpan = Math.max(size.x, size.z, size.y * 2.2, 40);
    const dist = maxSpan * 1.45;

    const dir = new THREE.Vector3();
    switch (preset) {
      case "iso":
        dir.set(0.68, 0.72, 0.88).normalize();
        break;
      case "top":
        // Tiny +Z bias avoids OrbitControls polar gimbal lock and keeps North (-Z) UP
        dir.set(0, 1, 0.002).normalize();
        break;
      case "bottom":
        dir.set(0, -1, 0.002).normalize();
        break;
      case "front":
        dir.set(0, 0.06, 1).normalize();
        break;
      case "side":
        dir.set(1, 0.06, 0).normalize();
        break;
    }

    const endTarget = center.clone();
    const endPos = endTarget.clone().addScaledVector(dir, dist);

    let endZoom = this.orthoCamera.zoom;
    if (this.projection === "orthographic") {
      const halfH = (this.orthoCamera.top - this.orthoCamera.bottom) * 0.5;
      const desiredHalfH = maxSpan * 0.68;
      endZoom = halfH / Math.max(desiredHalfH, 10);
    }

    this.cameraAnim = {
      startTime: performance.now(),
      durationMs: 260,
      startPos: this.activeCamera.position.clone(),
      endPos,
      startTarget: this.controls.target.clone(),
      endTarget,
      startZoom: this.orthoCamera.zoom,
      endZoom,
    };
  }

  frameCamera(widthMm: number, depthMm: number, heightMm: number) {
    this.cameraAnim = null;
    const radius = Math.max(widthMm, depthMm, heightMm * 2) * 0.9;
    this.perspCamera.position.set(radius * 0.9, radius * 0.95, radius * 1.15);
    this.controls.target.set(0, heightMm * 0.35, 0);

    if (this.projection === "orthographic") {
      this.orthoCamera.position.copy(this.perspCamera.position);
      const halfH = (this.orthoCamera.top - this.orthoCamera.bottom) * 0.5;
      const desired = Math.max(widthMm, depthMm) * 0.72;
      this.orthoCamera.zoom = halfH / Math.max(desired, 15);
      this.orthoCamera.updateProjectionMatrix();
    }

    this.controls.update();
  }

  stepAnimation(now: number) {
    const anim = this.cameraAnim;
    if (!anim) return;

    const rawT = (now - anim.startTime) / anim.durationMs;
    const t = Math.min(1, Math.max(0, rawT));
    const eased = 1 - (1 - t) ** 3;

    this.activeCamera.position.lerpVectors(anim.startPos, anim.endPos, eased);
    this.controls.target.lerpVectors(anim.startTarget, anim.endTarget, eased);

    if (this.projection === "orthographic") {
      this.orthoCamera.zoom =
        anim.startZoom + (anim.endZoom - anim.startZoom) * eased;
      this.orthoCamera.updateProjectionMatrix();
    }

    if (t >= 1) {
      this.cameraAnim = null;
    }
  }

  dispose() {
    this.controls.dispose();
  }
}
