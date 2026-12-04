import * as THREE from "three";
import type { Anchor3DLabel } from "./types";

/**
 * Renders 3 CAD-style bounding box dimension lines (W, D, H) around the active model
 * and exposes 3D anchor points for crisp HTML label projection.
 */
export class DimensionGuidesHelper {
  readonly group = new THREE.Group();
  private lines: THREE.LineSegments | null = null;
  private anchors: Anchor3DLabel[] = [];

  constructor() {
    this.group.visible = false;
  }

  setVisible(visible: boolean) {
    this.group.visible = visible;
  }

  getAnchors(): Anchor3DLabel[] {
    return this.group.visible ? this.anchors : [];
  }

  updateFromBox(box: THREE.Box3 | null) {
    if (this.lines) {
      this.group.remove(this.lines);
      this.lines.geometry.dispose();
      (this.lines.material as THREE.Material).dispose();
      this.lines = null;
    }
    this.anchors = [];

    if (!box || box.isEmpty()) return;

    const min = box.min;
    const max = box.max;
    const w = max.x - min.x;
    const d = max.z - min.z;
    const h = max.y - min.y;
    const off = Math.max(5, Math.min(12, Math.max(w, d) * 0.07));
    const tick = 2.2;
    const yFloor = 0.08;

    const pts: number[] = [];
    const seg = (
      x1: number,
      y1: number,
      z1: number,
      x2: number,
      y2: number,
      z2: number,
    ) => {
      pts.push(x1, y1, z1, x2, y2, z2);
    };

    // Width (X) along front (+Z)
    const wz = max.z + off;
    seg(min.x, yFloor, wz, max.x, yFloor, wz);
    seg(min.x, yFloor, max.z + 1.2, min.x, yFloor, wz + tick);
    seg(max.x, yFloor, max.z + 1.2, max.x, yFloor, wz + tick);
    this.anchors.push({
      id: "dim-w",
      worldPos: new THREE.Vector3((min.x + max.x) * 0.5, yFloor, wz + 2.5),
      text: `${w.toFixed(1)} mm`,
      subtext: "W",
      kind: "dimension",
    });

    // Depth (Y in STL / Z in Three.js) along right (+X)
    const dx = max.x + off;
    seg(dx, yFloor, min.z, dx, yFloor, max.z);
    seg(max.x + 1.2, yFloor, min.z, dx + tick, yFloor, min.z);
    seg(max.x + 1.2, yFloor, max.z, dx + tick, yFloor, max.z);
    this.anchors.push({
      id: "dim-d",
      worldPos: new THREE.Vector3(dx + 2.5, yFloor, (min.z + max.z) * 0.5),
      text: `${d.toFixed(1)} mm`,
      subtext: "D",
      kind: "dimension",
    });

    // Height (Z in STL / Y in Three.js) along back-right corner
    const hx = max.x + off;
    const hz = min.z;
    seg(hx, min.y, hz, hx, max.y, hz);
    seg(max.x + 1.2, min.y, hz, hx + tick, min.y, hz);
    seg(max.x + 1.2, max.y, hz, hx + tick, max.y, hz);
    this.anchors.push({
      id: "dim-h",
      worldPos: new THREE.Vector3(hx + 2.5, (min.y + max.y) * 0.5, hz),
      text: `${h.toFixed(1)} mm`,
      subtext: "H",
      kind: "dimension",
    });

    const geo = new THREE.BufferGeometry();
    geo.setAttribute("position", new THREE.Float32BufferAttribute(pts, 3));
    const mat = new THREE.LineBasicMaterial({
      color: "#94a3b8",
      transparent: true,
      opacity: 0.9,
      depthTest: false,
    });
    this.lines = new THREE.LineSegments(geo, mat);
    this.lines.renderOrder = 12;
    this.group.add(this.lines);
  }

  dispose() {
    if (this.lines) {
      this.group.remove(this.lines);
      this.lines.geometry.dispose();
      (this.lines.material as THREE.Material).dispose();
      this.lines = null;
    }
  }
}
