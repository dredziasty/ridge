import * as THREE from "three";
import type { Measurement3D } from "./types";

/**
 * Renders 3D point-to-point measurements, live hover snap marker, and a zero-allocation
 * draft rubber-band line. Pins auto-scale in screen space (~3.5 px) so they stay crisp
 * and unobtrusive even when zoomed tightly onto a 0.2 mm groove wall.
 */
export class MeasurementOverlay3D {
  readonly group = new THREE.Group();
  private committedGroup = new THREE.Group();
  private committedPins: THREE.Mesh[] = [];

  private sphereGeo = new THREE.SphereGeometry(1, 14, 12);
  private pinMat = new THREE.MeshBasicMaterial({
    color: "#f97316",
    depthTest: false,
  });
  private hoverMat = new THREE.MeshBasicMaterial({
    color: "#38bdf8",
    depthTest: false,
  });
  private mainLineMat = new THREE.LineBasicMaterial({
    color: "#f97316",
    depthTest: false,
  });
  private draftLineMat = new THREE.LineBasicMaterial({
    color: "#38bdf8",
    depthTest: false,
  });
  private helperLineMat = new THREE.LineBasicMaterial({
    color: "#94a3b8",
    transparent: true,
    opacity: 0.7,
    depthTest: false,
  });

  private hoverPin: THREE.Mesh;
  private pendingPin: THREE.Mesh;
  private draftPositions = new Float32Array(6);
  private draftLineGeo = new THREE.BufferGeometry();
  private draftLine: THREE.Line;

  private pinRadius = 0.42;

  constructor() {
    this.group.add(this.committedGroup);

    this.hoverPin = new THREE.Mesh(this.sphereGeo, this.hoverMat);
    this.hoverPin.visible = false;
    this.hoverPin.renderOrder = 25;
    this.hoverPin.scale.setScalar(this.pinRadius * 0.85);
    this.group.add(this.hoverPin);

    this.pendingPin = new THREE.Mesh(this.sphereGeo, this.pinMat);
    this.pendingPin.visible = false;
    this.pendingPin.renderOrder = 24;
    this.pendingPin.scale.setScalar(this.pinRadius);
    this.group.add(this.pendingPin);

    this.draftLineGeo.setAttribute(
      "position",
      new THREE.BufferAttribute(this.draftPositions, 3),
    );
    this.draftLine = new THREE.Line(this.draftLineGeo, this.draftLineMat);
    this.draftLine.visible = false;
    this.draftLine.frustumCulled = false;
    this.draftLine.renderOrder = 22;
    this.group.add(this.draftLine);
  }

  /**
   * Scales all measurement dots to a constant ~3.5 px screen radius (clamped 0.08..0.60 mm)
   * so dots look delicate from afar and pinpoint-precise when zoomed in.
   */
  updatePinScales(
    camera: THREE.PerspectiveCamera | THREE.OrthographicCamera,
    viewportHeight: number,
  ) {
    if (viewportHeight <= 0) return;

    const computeRadiusAt = (pos: THREE.Vector3): number => {
      let worldPerPx: number;
      if (camera instanceof THREE.PerspectiveCamera) {
        const dist = camera.position.distanceTo(pos);
        worldPerPx =
          (2 * dist * Math.tan(THREE.MathUtils.degToRad(camera.fov * 0.5))) /
          viewportHeight;
      } else {
        worldPerPx =
          (camera.top - camera.bottom) /
          (Math.max(camera.zoom, 0.05) * viewportHeight);
      }
      return Math.max(0.08, Math.min(0.6, worldPerPx * 3.4));
    };

    if (this.hoverPin.visible) {
      this.hoverPin.scale.setScalar(computeRadiusAt(this.hoverPin.position) * 0.85);
    }
    if (this.pendingPin.visible) {
      this.pendingPin.scale.setScalar(computeRadiusAt(this.pendingPin.position));
    }
    for (const pin of this.committedPins) {
      pin.scale.setScalar(computeRadiusAt(pin.position));
    }
  }

  setHoverPoint(worldPos: THREE.Vector3 | null) {
    if (!worldPos) {
      this.hoverPin.visible = false;
      return;
    }
    this.hoverPin.visible = true;
    this.hoverPin.position.copy(worldPos);
  }

  rebuildCommitted(measurements: Measurement3D[]) {
    this.disposeGroupGeometries(this.committedGroup);
    this.committedPins = [];

    for (const m of measurements) {
      this.committedPins.push(this.addPin(this.committedGroup, m.aWorld));
      this.committedPins.push(this.addPin(this.committedGroup, m.bWorld));

      const lineGeo = new THREE.BufferGeometry().setFromPoints([
        m.aWorld,
        m.bWorld,
      ]);
      const line = new THREE.Line(lineGeo, this.mainLineMat);
      line.renderOrder = 21;
      this.committedGroup.add(line);

      // Show orthogonal ΔXY + ΔZ legs when elevation difference is noticeable
      if (m.dzMm > 0.35 && m.planarMm > 0.35) {
        const corner = new THREE.Vector3(m.bWorld.x, m.aWorld.y, m.bWorld.z);
        const legGeo = new THREE.BufferGeometry().setFromPoints([
          m.aWorld,
          corner,
          m.bWorld,
        ]);
        const leg = new THREE.Line(legGeo, this.helperLineMat);
        leg.renderOrder = 20;
        this.committedGroup.add(leg);
      }
    }
  }

  updateDraft(
    pendingA: THREE.Vector3 | null,
    hoverWorld: THREE.Vector3 | null,
  ) {
    if (!pendingA) {
      this.pendingPin.visible = false;
      this.draftLine.visible = false;
      return;
    }

    this.pendingPin.visible = true;
    this.pendingPin.position.copy(pendingA);

    if (hoverWorld) {
      this.draftPositions[0] = pendingA.x;
      this.draftPositions[1] = pendingA.y;
      this.draftPositions[2] = pendingA.z;
      this.draftPositions[3] = hoverWorld.x;
      this.draftPositions[4] = hoverWorld.y;
      this.draftPositions[5] = hoverWorld.z;
      this.draftLineGeo.attributes.position.needsUpdate = true;
      this.draftLine.visible = true;
    } else {
      this.draftLine.visible = false;
    }
  }

  private addPin(target: THREE.Group, pos: THREE.Vector3): THREE.Mesh {
    const mesh = new THREE.Mesh(this.sphereGeo, this.pinMat);
    mesh.position.copy(pos);
    mesh.scale.setScalar(this.pinRadius);
    mesh.renderOrder = 24;
    target.add(mesh);
    return mesh;
  }

  private disposeGroupGeometries(group: THREE.Group) {
    for (const child of [...group.children]) {
      group.remove(child);
      if (child instanceof THREE.Line) {
        child.geometry.dispose();
      }
    }
  }

  dispose() {
    this.disposeGroupGeometries(this.committedGroup);
    this.committedPins = [];
    this.draftLineGeo.dispose();
    this.sphereGeo.dispose();
    this.pinMat.dispose();
    this.hoverMat.dispose();
    this.mainLineMat.dispose();
    this.draftLineMat.dispose();
    this.helperLineMat.dispose();
  }
}
