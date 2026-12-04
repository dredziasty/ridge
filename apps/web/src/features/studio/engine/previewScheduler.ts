import type {
  ColorOptions,
  InlayOptions,
  PrintMode,
} from "../model/studioTypes";
import type { PreviewHudStats, StlPreviewScene } from "./scene";
import {
  generateInlayPreview,
  generateMultiColorInlayPreview,
} from "./wasm";

export interface PreviewBuildResult {
  grooveFloorMm: number;
  stats: PreviewHudStats;
}

/**
 * Generates a single-color or multicolor WASM preview off the main thread
 * and pushes the resulting geometry into the active Three.js scene.
 */
export async function buildStudioPreview(
  mode: PrintMode,
  inlaySnap: InlayOptions,
  colorSnap: ColorOptions | null,
  quality: "draft" | "full",
  explodeMm: number,
  sceneCtrl: StlPreviewScene,
  isCancelled: () => boolean,
): Promise<PreviewBuildResult | null> {
  if (mode === "inlay") {
    const preview = await generateInlayPreview(inlaySnap, quality);
    if (isCancelled() || !preview) return null;
    sceneCtrl.setSingleInlay(preview, explodeMm, inlaySnap.base_mm);
    return {
      grooveFloorMm: preview.grooveFloorMm,
      stats: {
        widthMm: preview.widthMm,
        depthMm: preview.depthMm,
        heightMm: preview.heightMm,
        minElevationM: preview.minElevationM,
        maxElevationM: preview.maxElevationM,
        totalTriangles:
          preview.base.triangleCount + preview.insert.triangleCount,
        elapsedMs: preview.elapsedMs,
        insertHeightMm: preview.insertHeightMm,
        baseVolumeMm3: preview.baseVolumeMm3,
        insertVolumeMm3: preview.insertVolumeMm3,
        dfm: preview.dfm,
      },
    };
  }

  if (!colorSnap) return null;
  const preview = await generateMultiColorInlayPreview(
    inlaySnap,
    colorSnap,
    quality,
  );
  if (isCancelled() || !preview) return null;
  sceneCtrl.setMultiColorInlay(preview, explodeMm, inlaySnap.base_mm);
  return {
    grooveFloorMm: preview.grooveFloorMm,
    stats: {
      widthMm: preview.widthMm,
      depthMm: preview.depthMm,
      heightMm: preview.heightMm,
      minElevationM: preview.minElevationM,
      maxElevationM: preview.maxElevationM,
      totalTriangles: preview.totalTriangles,
      elapsedMs: preview.elapsedMs,
      insertHeightMm: preview.insertHeightMm,
      baseVolumeMm3: preview.baseVolumeMm3,
      insertVolumeMm3: preview.insertVolumeMm3,
      dfm: preview.dfm,
    },
  };
}
