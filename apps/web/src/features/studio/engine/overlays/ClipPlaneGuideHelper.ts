import * as THREE from "three";
import type { ClipAxis } from "./types";

/**
 * Renders a subtle translucent outline indicating the active cross-section clipping plane.
 */
export class ClipPlaneGuideHelper {
  readonly group = new THREE.Group();
  private loop: THREE.LineLoop | null = null;

  constructor() {
    this.group.visible = false;
  }

  update(axis: ClipAxis, worldPos: number, box: THREE.Box3 | null) {
    if (this.loop) {
      this.group.remove(this.loop);
      this.loop.geometry.dispose();
      (this.loop.material as THREE.Material).dispose();
      this.loop = null;
    }

    if (axis === "off" || !box || box.isEmpty()) {
      this.group.visible = false;
      return;
    }

    this.group.visible = true;
    const pad = 4;
    const minX = box.min.x - pad;
    const maxX = box.max.x + pad;
    const minY = Math.max(0, box.min.y);
    const maxY = box.max.y + pad;
    const minZ = box.min.z - pad;
    const maxZ = box.max.z + pad;

    let verts: number[];
    if (axis === "z") {
      verts = [
        minX, worldPos, minZ,
        maxX, worldPos, minZ,
        maxX, worldPos, maxZ,
        minX, worldPos, maxZ,
      ];
    } else if (axis === "x") {
      verts = [
        worldPos, minY, minZ,
        worldPos, maxY, minZ,
        worldPos, maxY, maxZ,
        worldPos, minY, maxZ,
      ];
    } else {
      verts = [
        minX, minY, worldPos,
        maxX, minY, worldPos,
        maxX, maxY, worldPos,
        minX, maxY, worldPos,
      ];
    }

    const geo = new THREE.BufferGeometry();
    geo.setAttribute("position", new THREE.Float32BufferAttribute(verts, 3));
    const mat = new THREE.LineBasicMaterial({
      color: "#f97316",
      transparent: true,
      opacity: 0.75,
    });
    this.loop = new THREE.LineLoop(geo, mat);
    this.loop.renderOrder = 14;
    this.group.add(this.loop);
  }

  dispose() {
    if (this.loop) {
      this.group.remove(this.loop);
      this.loop.geometry.dispose();
      (this.loop.material as THREE.Material).dispose();
      this.loop = null;
    }
  }
}
