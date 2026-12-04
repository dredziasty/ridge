import * as THREE from "three";
import type { MaterialPalette, PrintMode } from "../model/studioTypes";
import { MeshRaycastGrid } from "./raycastAccel";
import type {
  InlayPreviewData,
  MaterialPartBuffers,
  MultiColorInlayPreviewData,
} from "./wasm";

export interface SceneVisualState {
  mode: PrintMode;
  baseColor: string;
  insertColor: string;
  palette: MaterialPalette;
  wireframe: boolean;
  showBase: boolean;
  showInsert: boolean;
  grooveFloorMm: number;
  explodeMm: number;
}

export interface ElevationMapping {
  minElevM: number;
  maxElevM: number;
  baseFloorMm: number;
  topTerrainMm: number;
}

export interface AcceleratedTarget {
  mesh: THREE.Mesh;
  grid: MeshRaycastGrid;
}

function buildGeometry(part: MaterialPartBuffers): THREE.BufferGeometry {
  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.BufferAttribute(part.positions, 3));
  geo.setAttribute("normal", new THREE.BufferAttribute(part.normals, 3));
  return geo;
}

/**
 * Owns the 3D terrain base (single & 4-material multicolor) and route insert meshes,
 * their materials, bounding boxes, and CSR raycast grids.
 */
export class SceneMeshRig {
  readonly modelGroup: THREE.Group;
  private centerGroup: THREE.Group;

  private singleBaseMat: THREE.MeshStandardMaterial;
  private singleBaseMesh: THREE.Mesh;

  private multiBaseGroup: THREE.Group;
  private multiBaseMats: THREE.MeshStandardMaterial[];
  private multiBaseMeshes: THREE.Mesh[];

  private insertMat: THREE.MeshStandardMaterial;
  private insertMesh: THREE.Mesh;

  private singleBaseGrid: MeshRaycastGrid | null = null;
  private multiBaseGrids: (MeshRaycastGrid | null)[] = [null, null, null, null];
  private insertGrid: MeshRaycastGrid | null = null;

  currentMode: PrintMode;
  showBaseFlag: boolean;
  showInsertFlag: boolean;
  readonly modelBox = new THREE.Box3();
  readonly baseOnlyBox = new THREE.Box3();
  previewWidthMm = 110;
  previewDepthMm = 110;
  elevMap: ElevationMapping | null = null;

  constructor(initial: SceneVisualState) {
    this.currentMode = initial.mode;
    this.showBaseFlag = initial.showBase;
    this.showInsertFlag = initial.showInsert;

    // Map STL +Z (up) -> Three.js +Y (up), keeping +X east and north toward -Z
    this.modelGroup = new THREE.Group();
    this.modelGroup.rotation.x = -Math.PI / 2;

    this.centerGroup = new THREE.Group();
    this.modelGroup.add(this.centerGroup);

    this.singleBaseMat = new THREE.MeshStandardMaterial({
      color: initial.baseColor,
      roughness: 0.68,
      metalness: 0.04,
      wireframe: initial.wireframe,
    });
    this.singleBaseMesh = new THREE.Mesh(
      new THREE.BufferGeometry(),
      this.singleBaseMat,
    );
    this.centerGroup.add(this.singleBaseMesh);

    const roughnessByMat = [0.78, 0.72, 0.25, 0.45];
    const multiColors = [
      initial.palette.terrain,
      initial.palette.rock,
      initial.palette.water,
      initial.palette.label,
    ];
    this.multiBaseGroup = new THREE.Group();
    this.centerGroup.add(this.multiBaseGroup);

    this.multiBaseMats = multiColors.map(
      (hex, i) =>
        new THREE.MeshStandardMaterial({
          color: hex,
          roughness: roughnessByMat[i],
          metalness: i === 2 ? 0.15 : 0.04,
          wireframe: initial.wireframe,
        }),
    );
    this.multiBaseMeshes = this.multiBaseMats.map((mat) => {
      const m = new THREE.Mesh(new THREE.BufferGeometry(), mat);
      m.visible = false;
      this.multiBaseGroup.add(m);
      return m;
    });

    this.insertMat = new THREE.MeshStandardMaterial({
      color: initial.insertColor,
      roughness: 0.45,
      metalness: 0.05,
      wireframe: initial.wireframe,
    });
    this.insertMesh = new THREE.Mesh(
      new THREE.BufferGeometry(),
      this.insertMat,
    );
    this.centerGroup.add(this.insertMesh);
  }

  get allMaterials(): THREE.MeshStandardMaterial[] {
    return [this.singleBaseMat, ...this.multiBaseMats, this.insertMat];
  }

  getAcceleratedTargets(): AcceleratedTarget[] {
    const targets: AcceleratedTarget[] = [];
    if (this.showBaseFlag) {
      if (
        this.currentMode === "inlay" &&
        this.singleBaseMesh.visible &&
        this.singleBaseGrid
      ) {
        targets.push({ mesh: this.singleBaseMesh, grid: this.singleBaseGrid });
      } else if (
        this.currentMode === "multicolor" &&
        this.multiBaseGroup.visible
      ) {
        for (let i = 0; i < 4; i++) {
          const m = this.multiBaseMeshes[i];
          const g = this.multiBaseGrids[i];
          if (m.visible && g) targets.push({ mesh: m, grid: g });
        }
      }
    }
    if (this.showInsertFlag && this.insertMesh.visible && this.insertGrid) {
      targets.push({ mesh: this.insertMesh, grid: this.insertGrid });
    }
    return targets;
  }

  applyVisuals(v: SceneVisualState) {
    this.currentMode = v.mode;
    this.showBaseFlag = v.showBase;
    this.showInsertFlag = v.showInsert;

    this.singleBaseMesh.visible = v.mode === "inlay" && v.showBase;
    this.multiBaseGroup.visible = v.mode === "multicolor" && v.showBase;

    this.singleBaseMat.color.set(v.baseColor);
    this.singleBaseMat.wireframe = v.wireframe;
    this.singleBaseMat.needsUpdate = true;

    const multiColors = [
      v.palette.terrain,
      v.palette.rock,
      v.palette.water,
      v.palette.label,
    ];
    for (let i = 0; i < 4; i++) {
      this.multiBaseMats[i].color.set(multiColors[i]);
      this.multiBaseMats[i].wireframe = v.wireframe;
      this.multiBaseMats[i].needsUpdate = true;
    }

    this.insertMat.color.set(v.insertColor);
    this.insertMat.wireframe = v.wireframe;
    this.insertMat.needsUpdate = true;

    this.insertMesh.visible = v.showInsert;
    this.insertMesh.position.z = v.grooveFloorMm + v.explodeMm;
  }

  setClippingPlanes(planes: THREE.Plane[], side: THREE.Side) {
    for (const mat of this.allMaterials) {
      mat.clippingPlanes = planes;
      mat.side = side;
      mat.needsUpdate = true;
    }
  }

  recomputeBounds(): { fullBox: THREE.Box3; baseBox: THREE.Box3 } {
    this.modelGroup.updateMatrixWorld(true);

    const fullBox = new THREE.Box3();
    const baseBox = new THREE.Box3();
    const addMeshBox = (mesh: THREE.Mesh, target: THREE.Box3) => {
      const pos = mesh.geometry.getAttribute("position");
      if (!pos || pos.count === 0) return;
      mesh.geometry.computeBoundingBox();
      if (!mesh.geometry.boundingBox) return;
      const b = mesh.geometry.boundingBox.clone().applyMatrix4(mesh.matrixWorld);
      target.union(b);
    };

    if (this.currentMode === "inlay") {
      if (this.showBaseFlag) addMeshBox(this.singleBaseMesh, baseBox);
    } else if (this.showBaseFlag) {
      for (const m of this.multiBaseMeshes) {
        if (m.visible) addMeshBox(m, baseBox);
      }
    }

    if (!baseBox.isEmpty()) fullBox.union(baseBox);
    if (this.showInsertFlag) addMeshBox(this.insertMesh, fullBox);

    this.baseOnlyBox.copy(baseBox);
    this.modelBox.copy(fullBox);
    return { fullBox, baseBox };
  }

  setSingleInlay(
    preview: InlayPreviewData,
    explodeMm: number,
    effectiveBaseMm: number,
  ) {
    this.previewWidthMm = preview.widthMm;
    this.previewDepthMm = preview.depthMm;
    this.elevMap = {
      minElevM: preview.minElevationM,
      maxElevM: preview.maxElevationM,
      baseFloorMm: effectiveBaseMm,
      topTerrainMm: preview.heightMm,
    };

    this.centerGroup.position.set(
      -preview.widthMm * 0.5,
      -preview.depthMm * 0.5,
      0,
    );
    this.singleBaseMesh.geometry.dispose();
    this.singleBaseMesh.geometry = buildGeometry(preview.base);
    this.singleBaseGrid =
      preview.base.triangleCount > 0
        ? new MeshRaycastGrid(preview.base.positions)
        : null;

    this.setInsert(preview.insert, preview.grooveFloorMm, explodeMm);
  }

  setMultiColorInlay(
    preview: MultiColorInlayPreviewData,
    explodeMm: number,
    effectiveBaseMm: number,
  ) {
    this.previewWidthMm = preview.widthMm;
    this.previewDepthMm = preview.depthMm;
    this.elevMap = {
      minElevM: preview.minElevationM,
      maxElevM: preview.maxElevationM,
      baseFloorMm: effectiveBaseMm,
      topTerrainMm: preview.heightMm,
    };

    this.centerGroup.position.set(
      -preview.widthMm * 0.5,
      -preview.depthMm * 0.5,
      0,
    );
    for (let i = 0; i < 4; i++) {
      const part = preview.baseParts[i];
      const mesh = this.multiBaseMeshes[i];
      mesh.geometry.dispose();
      if (part.triangleCount === 0) {
        mesh.geometry = new THREE.BufferGeometry();
        mesh.visible = false;
        this.multiBaseGrids[i] = null;
      } else {
        mesh.geometry = buildGeometry(part);
        mesh.visible = true;
        this.multiBaseGrids[i] = new MeshRaycastGrid(part.positions);
      }
    }

    this.setInsert(preview.insert, preview.grooveFloorMm, explodeMm);
  }

  private setInsert(
    insert: MaterialPartBuffers,
    grooveFloorMm: number,
    explodeMm: number,
  ) {
    this.insertMesh.geometry.dispose();
    this.insertMesh.geometry = buildGeometry(insert);
    this.insertGrid =
      insert.triangleCount > 0 ? new MeshRaycastGrid(insert.positions) : null;
    this.insertMesh.position.z = grooveFloorMm + explodeMm;
  }

  dispose() {
    this.singleBaseMesh.geometry.dispose();
    this.singleBaseMat.dispose();
    for (const m of this.multiBaseMeshes) m.geometry.dispose();
    for (const mat of this.multiBaseMats) mat.dispose();
    this.insertMesh.geometry.dispose();
    this.insertMat.dispose();
  }
}
