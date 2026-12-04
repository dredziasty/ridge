import * as THREE from "three";
import type { ElevationMapping, SceneMeshRig } from "./sceneMeshes";
import type {
  Anchor3DLabel,
  ClipAxis,
  Measurement3D,
  ProbeReadout,
  ProjectedLabel,
} from "./sceneOverlays";

export interface SurfaceHit {
  world: THREE.Vector3;
  mm: [number, number, number];
  screenX: number;
  screenY: number;
}

export function configureClipPlane(
  clipPlane: THREE.Plane,
  axis: ClipAxis,
  positionMm: number,
  box: THREE.Box3,
): number {
  if (axis === "z") {
    const worldCut = Math.max(0.05, positionMm);
    clipPlane.set(new THREE.Vector3(0, -1, 0), worldCut);
    return worldCut;
  }
  if (axis === "x") {
    const worldCut = box.min.x + positionMm;
    clipPlane.set(new THREE.Vector3(-1, 0, 0), worldCut);
    return worldCut;
  }
  // Y axis: slice from South/Front (+Z) toward North/Back (-Z)
  const worldCut = box.max.z - positionMm;
  clipPlane.set(new THREE.Vector3(0, 0, -1), worldCut);
  return worldCut;
}

export function raycastMeshRig(
  domElement: HTMLElement,
  clientX: number,
  clientY: number,
  camera: THREE.PerspectiveCamera | THREE.OrthographicCamera,
  raycaster: THREE.Raycaster,
  meshRig: SceneMeshRig,
  activeClip: THREE.Plane | null,
): SurfaceHit | null {
  const targets = meshRig.getAcceleratedTargets();
  if (targets.length === 0) return null;

  const rect = domElement.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) return null;

  const screenX = clientX - rect.left;
  const screenY = clientY - rect.top;
  const ndc = new THREE.Vector2(
    (screenX / rect.width) * 2 - 1,
    -(screenY / rect.height) * 2 + 1,
  );

  raycaster.setFromCamera(ndc, camera);
  const doubleSided = activeClip !== null;

  let bestDist = Number.POSITIVE_INFINITY;
  let bestPoint: THREE.Vector3 | null = null;

  for (const { mesh, grid } of targets) {
    const hit = grid.raycastWorld(
      raycaster.ray,
      mesh,
      activeClip,
      doubleSided,
      bestDist,
    );
    if (hit && hit.distance < bestDist) {
      bestDist = hit.distance;
      bestPoint = hit.point;
    }
  }

  if (!bestPoint) return null;
  const stlX = bestPoint.x + meshRig.previewWidthMm * 0.5;
  const stlY = -bestPoint.z + meshRig.previewDepthMm * 0.5;
  const stlZ = Math.max(0, bestPoint.y);
  return {
    world: bestPoint,
    mm: [stlX, stlY, stlZ],
    screenX,
    screenY,
  };
}

export function buildProbeReadout(
  hit: SurfaceHit,
  elevMap: ElevationMapping | null,
): ProbeReadout {
  const [xMm, yMm, zMm] = hit.mm;
  let elevationM: number | null = null;
  if (elevMap) {
    const spanZ = elevMap.topTerrainMm - elevMap.baseFloorMm;
    if (spanZ > 0.1 && zMm >= elevMap.baseFloorMm - 0.1) {
      const frac = Math.max(
        0,
        Math.min(1, (zMm - elevMap.baseFloorMm) / spanZ),
      );
      elevationM =
        elevMap.minElevM + frac * (elevMap.maxElevM - elevMap.minElevM);
    }
  }

  return {
    xMm,
    yMm,
    zMm,
    layerAt02: Math.max(1, Math.round(zMm / 0.2)),
    elevationM,
    screenX: hit.screenX,
    screenY: hit.screenY,
  };
}

export function computeMeasurement3D(
  id: number,
  a: { world: THREE.Vector3; mm: [number, number, number] },
  b: { world: THREE.Vector3; mm: [number, number, number] },
): Measurement3D | null {
  const dxMm = Math.abs(b.mm[0] - a.mm[0]);
  const dyMm = Math.abs(b.mm[1] - a.mm[1]);
  const dzMm = Math.abs(b.mm[2] - a.mm[2]);
  const planarMm = Math.hypot(dxMm, dyMm);
  const distanceMm = Math.hypot(planarMm, dzMm);
  if (distanceMm < 0.05) return null;

  const slopeDeg =
    planarMm > 1e-4
      ? (Math.atan2(dzMm, planarMm) * 180) / Math.PI
      : dzMm > 1e-4
        ? 90
        : 0;

  return {
    id,
    aWorld: a.world,
    bWorld: b.world,
    aMm: a.mm,
    bMm: b.mm,
    distanceMm,
    dxMm,
    dyMm,
    dzMm,
    planarMm,
    slopeDeg,
  };
}

export function projectAnchorsToScreen(
  anchors: Anchor3DLabel[],
  camera: THREE.PerspectiveCamera | THREE.OrthographicCamera,
  viewportWidth: number,
  viewportHeight: number,
): { projected: ProjectedLabel[]; signature: string } {
  const projected: ProjectedLabel[] = [];
  let signature = "";

  for (const a of anchors) {
    const v = a.worldPos.clone().project(camera);
    const visible = v.z >= -1 && v.z <= 1;
    const sx = Math.round((v.x + 1) * 0.5 * viewportWidth * 2) / 2;
    const sy = Math.round((-v.y + 1) * 0.5 * viewportHeight * 2) / 2;
    projected.push({
      id: a.id,
      x: sx,
      y: sy,
      visible,
      text: a.text,
      subtext: a.subtext,
      kind: a.kind,
    });
    signature += `${a.id}:${sx},${sy},${visible ? 1 : 0},${a.text}|`;
  }

  return { projected, signature };
}
