import type * as THREE from "three";

export type CameraProjection = "perspective" | "orthographic";
export type CameraPreset = "iso" | "top" | "bottom" | "front" | "side";
export type ClipAxis = "off" | "z" | "x" | "y";
export type BuildPlatePresetId = "none" | "180" | "220" | "256" | "300";

export interface BuildPlatePreset {
  id: BuildPlatePresetId;
  label: string;
  sizeMm: number;
  subtitle: string;
}

export const BUILD_PLATE_PRESETS: readonly BuildPlatePreset[] = [
  { id: "180", label: "180 × 180", sizeMm: 180, subtitle: "Bambu A1 mini" },
  { id: "220", label: "220 × 220", sizeMm: 220, subtitle: "Prusa MK4 / Ender" },
  { id: "256", label: "256 × 256", sizeMm: 256, subtitle: "Bambu P1 / X1 / A1" },
  { id: "300", label: "300 × 300", sizeMm: 300, subtitle: "Duży stół" },
  { id: "none", label: "Ukryj stół", sizeMm: 0, subtitle: "Brak siatki" },
] as const;

export interface Measurement3D {
  id: number;
  aWorld: THREE.Vector3;
  bWorld: THREE.Vector3;
  aMm: [number, number, number];
  bMm: [number, number, number];
  distanceMm: number;
  dxMm: number;
  dyMm: number;
  dzMm: number;
  planarMm: number;
  slopeDeg: number;
}

export interface MeasurementSummary {
  id: number;
  aMm: [number, number, number];
  bMm: [number, number, number];
  distanceMm: number;
  dxMm: number;
  dyMm: number;
  dzMm: number;
  planarMm: number;
  slopeDeg: number;
}

export interface ProjectedLabel {
  id: string;
  x: number;
  y: number;
  visible: boolean;
  text: string;
  subtext?: string;
  kind: "measurement" | "draft" | "dimension";
}

export interface ProbeReadout {
  xMm: number;
  yMm: number;
  zMm: number;
  layerAt02: number;
  elevationM: number | null;
  screenX: number;
  screenY: number;
}

export interface ModelBoundsMm {
  widthMm: number;
  depthMm: number;
  heightMm: number;
}

export interface Anchor3DLabel {
  id: string;
  worldPos: THREE.Vector3;
  text: string;
  subtext?: string;
  kind: "measurement" | "draft" | "dimension";
}
