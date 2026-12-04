import * as THREE from "three";
import { BUILD_PLATE_PRESETS, type BuildPlatePresetId } from "./types";

/**
 * Renders a printer build plate grid (10 mm minor / 50 mm major) with outer perimeter
 * and front-edge indicator, turning red when the model exceeds the bed bounds.
 */
export class BuildPlateHelper {
  readonly group = new THREE.Group();
  private preset: BuildPlatePresetId = "256";
  private exceeds = false;
  private minorLines: THREE.LineSegments | null = null;
  private majorLines: THREE.LineSegments | null = null;
  private borderLine: THREE.LineLoop | null = null;
  private frontTick: THREE.LineLoop | null = null;

  constructor(initial: BuildPlatePresetId = "256") {
    this.group.position.y = -0.05;
    this.setPreset(initial);
  }

  get sizeMm(): number {
    const found = BUILD_PLATE_PRESETS.find((p) => p.id === this.preset);
    return found?.sizeMm ?? 0;
  }

  setPreset(preset: BuildPlatePresetId) {
    if (this.preset === preset && this.borderLine) return;
    this.preset = preset;
    this.rebuild();
  }

  setExceeds(exceeds: boolean) {
    if (this.exceeds === exceeds) return;
    this.exceeds = exceeds;
    this.applyBorderColor();
  }

  private applyBorderColor() {
    const color = this.exceeds ? "#ef4444" : "#5b6476";
    if (this.borderLine) {
      (this.borderLine.material as THREE.LineBasicMaterial).color.set(color);
    }
    if (this.frontTick) {
      (this.frontTick.material as THREE.LineBasicMaterial).color.set(
        this.exceeds ? "#ef4444" : "#f97316",
      );
    }
  }

  private clear() {
    for (const obj of [
      this.minorLines,
      this.majorLines,
      this.borderLine,
      this.frontTick,
    ]) {
      if (!obj) continue;
      this.group.remove(obj);
      obj.geometry.dispose();
      (obj.material as THREE.Material).dispose();
    }
    this.minorLines = null;
    this.majorLines = null;
    this.borderLine = null;
    this.frontTick = null;
  }

  private rebuild() {
    this.clear();
    const size = this.sizeMm;
    if (size <= 0) {
      this.group.visible = false;
      return;
    }
    this.group.visible = true;

    const half = size * 0.5;
    const minorPos: number[] = [];
    const majorPos: number[] = [];

    const maxStep = Math.floor(half / 10) * 10;
    for (let v = -maxStep; v <= maxStep; v += 10) {
      if (Math.abs(v) >= half - 0.1) continue;
      const target = v % 50 === 0 ? majorPos : minorPos;
      target.push(v, 0, -half, v, 0, half);
      target.push(-half, 0, v, half, 0, v);
    }

    if (minorPos.length > 0) {
      const geo = new THREE.BufferGeometry();
      geo.setAttribute("position", new THREE.Float32BufferAttribute(minorPos, 3));
      const mat = new THREE.LineBasicMaterial({
        color: "#262b35",
        transparent: true,
        opacity: 0.75,
      });
      this.minorLines = new THREE.LineSegments(geo, mat);
      this.group.add(this.minorLines);
    }

    if (majorPos.length > 0) {
      const geo = new THREE.BufferGeometry();
      geo.setAttribute("position", new THREE.Float32BufferAttribute(majorPos, 3));
      const mat = new THREE.LineBasicMaterial({
        color: "#3d4554",
        transparent: true,
        opacity: 0.9,
      });
      this.majorLines = new THREE.LineSegments(geo, mat);
      this.group.add(this.majorLines);
    }

    const borderGeo = new THREE.BufferGeometry();
    borderGeo.setAttribute(
      "position",
      new THREE.Float32BufferAttribute(
        [-half, 0.02, -half, half, 0.02, -half, half, 0.02, half, -half, 0.02, half],
        3,
      ),
    );
    const borderMat = new THREE.LineBasicMaterial({ color: "#5b6476" });
    this.borderLine = new THREE.LineLoop(borderGeo, borderMat);
    this.group.add(this.borderLine);

    // Subtle front-edge arrow (+Z world = south/front of build plate)
    const tickGeo = new THREE.BufferGeometry();
    tickGeo.setAttribute(
      "position",
      new THREE.Float32BufferAttribute(
        [-6, 0.04, half + 2, 6, 0.04, half + 2, 0, 0.04, half + 8],
        3,
      ),
    );
    const tickMat = new THREE.LineBasicMaterial({ color: "#f97316" });
    this.frontTick = new THREE.LineLoop(tickGeo, tickMat);
    this.group.add(this.frontTick);

    this.applyBorderColor();
  }

  dispose() {
    this.clear();
  }
}
