import type { ColorOptions, InlayOptions, RouteDemData } from "../model/studioTypes";
import type { DfmMetrics } from "./dfm";

export type PreviewQuality = "draft" | "full";

export interface MaterialPartBuffers {
  positions: Float32Array;
  normals: Float32Array;
  triangleCount: number;
}

export interface InlayPreviewData {
  base: MaterialPartBuffers;
  insert: MaterialPartBuffers;
  grooveFloorMm: number;
  insertHeightMm: number;
  baseVolumeMm3: number;
  insertVolumeMm3: number;
  widthMm: number;
  depthMm: number;
  heightMm: number;
  minElevationM: number;
  maxElevationM: number;
  dfm: DfmMetrics;
  elapsedMs: number;
}

export interface MultiColorInlayPreviewData {
  baseParts: [
    MaterialPartBuffers,
    MaterialPartBuffers,
    MaterialPartBuffers,
    MaterialPartBuffers,
  ];
  insert: MaterialPartBuffers;
  grooveFloorMm: number;
  insertHeightMm: number;
  baseVolumeMm3: number;
  insertVolumeMm3: number;
  widthMm: number;
  depthMm: number;
  heightMm: number;
  minElevationM: number;
  maxElevationM: number;
  totalTriangles: number;
  dfm: DfmMetrics;
  elapsedMs: number;
}

export type WorkerRequest =
  | {
      type: "set-dem";
      dem: RouteDemData | null;
    }
  | {
      type: "build-inlay";
      requestId: number;
      quality: PreviewQuality;
      options: InlayOptions;
    }
  | {
      type: "build-multicolor-inlay";
      requestId: number;
      quality: PreviewQuality;
      options: InlayOptions;
      colors: ColorOptions;
    }
  | {
      type: "build-tolerance-test";
      requestId: number;
      options: InlayOptions;
    };

export type WorkerResponse =
  | {
      type: "inlay-result";
      requestId: number;
      data: InlayPreviewData;
    }
  | {
      type: "multicolor-result";
      requestId: number;
      data: MultiColorInlayPreviewData;
    }
  | {
      type: "tolerance-test-result";
      requestId: number;
      stlBytes: Uint8Array;
    }
  | {
      type: "error";
      requestId: number;
      message: string;
    };
