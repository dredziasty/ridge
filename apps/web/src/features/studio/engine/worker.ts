import init, {
  build_inlay_preview,
  build_multicolor_inlay_preview,
  build_tolerance_test_stl,
} from "../../../lib/wasm/ridge-stl/ridge_stl_wasm.js";
import type { RouteDemData } from "../model/studioTypes";
import type { DfmMetrics } from "./dfm";
import type {
  InlayPreviewData,
  MaterialPartBuffers,
  MultiColorInlayPreviewData,
  WorkerRequest,
  WorkerResponse,
} from "./workerTypes";

const workerScope = self as unknown as {
  onmessage: ((event: MessageEvent<WorkerRequest>) => void) | null;
  postMessage(message: WorkerResponse, transfer?: Transferable[]): void;
};

const EMPTY_WATER_MASK = new Uint8Array(0);
let wasmInitPromise: Promise<unknown> | null = null;
let fullDem: RouteDemData | null = null;
let draftDem: RouteDemData | null = null;

function downsampleDem(src: RouteDemData): RouteDemData {
  if (Math.max(src.cols, src.rows) <= 115) return src;

  const cols = Math.max(48, Math.round(src.cols * 0.5));
  const rows = Math.max(48, Math.round(src.rows * 0.5));
  const elevationsM = new Float32Array(cols * rows);

  for (let r = 0; r < rows; r++) {
    const sy = (r / (rows - 1)) * (src.rows - 1);
    const y0 = Math.floor(sy);
    const y1 = Math.min(y0 + 1, src.rows - 1);
    const fy = sy - y0;
    for (let c = 0; c < cols; c++) {
      const sx = (c / (cols - 1)) * (src.cols - 1);
      const x0 = Math.floor(sx);
      const x1 = Math.min(x0 + 1, src.cols - 1);
      const fx = sx - x0;

      const h00 = src.elevationsM[y0 * src.cols + x0];
      const h10 = src.elevationsM[y0 * src.cols + x1];
      const h01 = src.elevationsM[y1 * src.cols + x0];
      const h11 = src.elevationsM[y1 * src.cols + x1];
      const top = h00 + (h10 - h00) * fx;
      const bot = h01 + (h11 - h01) * fx;
      elevationsM[r * cols + c] = top + (bot - top) * fy;
    }
  }

  let waterMask: Uint8Array | null = null;
  if (src.waterMask) {
    const sc = src.cols - 1;
    const sr = src.rows - 1;
    const dc = cols - 1;
    const dr = rows - 1;
    waterMask = new Uint8Array(dc * dr);
    for (let r = 0; r < dr; r++) {
      const sy = Math.min(sr - 1, Math.round(((r + 0.5) / dr) * sr - 0.5));
      for (let c = 0; c < dc; c++) {
        const sx = Math.min(sc - 1, Math.round(((c + 0.5) / dc) * sc - 0.5));
        waterMask[r * dc + c] = src.waterMask[sy * sc + sx];
      }
    }
  }

  return {
    cols,
    rows,
    widthM: src.widthM,
    depthM: src.depthM,
    elevationsM,
    routeXyM: src.routeXyM,
    waterMask,
    demSourceUsed: src.demSourceUsed,
  };
}

function ensureWasmReady(): Promise<unknown> {
  if (!wasmInitPromise) {
    wasmInitPromise = init();
  }
  return wasmInitPromise;
}

function toTransferable(arr: Float32Array): Float32Array<ArrayBuffer> {
  if (
    arr.buffer instanceof ArrayBuffer &&
    arr.byteOffset === 0 &&
    arr.byteLength === arr.buffer.byteLength
  ) {
    return arr as Float32Array<ArrayBuffer>;
  }
  const copy = new Float32Array(new ArrayBuffer(arr.byteLength));
  copy.set(arr);
  return copy;
}

function collectTransfers(parts: MaterialPartBuffers[]): Transferable[] {
  const transfers: Transferable[] = [];
  for (const part of parts) {
    if (part.positions.buffer instanceof ArrayBuffer) {
      transfers.push(part.positions.buffer);
    }
    if (part.normals.buffer instanceof ArrayBuffer) {
      transfers.push(part.normals.buffer);
    }
  }
  return transfers;
}

workerScope.onmessage = async (event: MessageEvent<WorkerRequest>) => {
  const msg = event.data;

  if (msg.type === "set-dem") {
    fullDem = msg.dem;
    draftDem = msg.dem ? downsampleDem(msg.dem) : null;
    return;
  }

  if (msg.type === "build-tolerance-test") {
    try {
      await ensureWasmReady();
      const raw = build_tolerance_test_stl(JSON.stringify(msg.options));
      const copy = new Uint8Array(new ArrayBuffer(raw.byteLength));
      copy.set(raw);
      workerScope.postMessage(
        {
          type: "tolerance-test-result",
          requestId: msg.requestId,
          stlBytes: copy,
        },
        [copy.buffer],
      );
    } catch (err) {
      workerScope.postMessage({
        type: "error",
        requestId: msg.requestId,
        message: err instanceof Error ? err.message : String(err),
      });
    }
    return;
  }

  const dem = msg.quality === "draft" ? draftDem : fullDem;
  if (!dem) {
    workerScope.postMessage({
      type: "error",
      requestId: msg.requestId,
      message: "Brak danych DEM w workerze",
    });
    return;
  }

  try {
    await ensureWasmReady();
    const started = performance.now();

    if (msg.type === "build-inlay") {
      const result = build_inlay_preview(
        dem.cols,
        dem.rows,
        dem.widthM,
        dem.depthM,
        dem.elevationsM,
        dem.routeXyM,
        JSON.stringify(msg.options),
      );

      try {
        const base: MaterialPartBuffers = {
          positions: toTransferable(result.take_base_positions()),
          normals: toTransferable(result.take_base_normals()),
          triangleCount: result.base_triangles,
        };
        const insert: MaterialPartBuffers = {
          positions: toTransferable(result.take_insert_positions()),
          normals: toTransferable(result.take_insert_normals()),
          triangleCount: result.insert_triangles,
        };
        const data: InlayPreviewData = {
          base,
          insert,
          grooveFloorMm: result.groove_floor_mm,
          insertHeightMm: result.insert_height_mm,
          baseVolumeMm3: result.base_volume_mm3,
          insertVolumeMm3: result.insert_volume_mm3,
          widthMm: result.width_mm,
          depthMm: result.depth_mm,
          heightMm: result.height_mm,
          minElevationM: result.min_elevation_m,
          maxElevationM: result.max_elevation_m,
          dfm: JSON.parse(result.dfm_json) as DfmMetrics,
          elapsedMs: performance.now() - started,
        };

        workerScope.postMessage(
          { type: "inlay-result", requestId: msg.requestId, data },
          collectTransfers([base, insert]),
        );
      } finally {
        result.free();
      }
      return;
    }

    const result = build_multicolor_inlay_preview(
      dem.cols,
      dem.rows,
      dem.widthM,
      dem.depthM,
      dem.elevationsM,
      dem.routeXyM,
      dem.waterMask ?? EMPTY_WATER_MASK,
      JSON.stringify(msg.options),
      JSON.stringify(msg.colors),
    );

    try {
      const basePart = (id: number): MaterialPartBuffers => ({
        positions: toTransferable(result.take_base_positions(id)),
        normals: toTransferable(result.take_base_normals(id)),
        triangleCount: result.base_triangle_count(id),
      });
      const baseParts: [
        MaterialPartBuffers,
        MaterialPartBuffers,
        MaterialPartBuffers,
        MaterialPartBuffers,
      ] = [basePart(0), basePart(1), basePart(2), basePart(3)];
      const insert: MaterialPartBuffers = {
        positions: toTransferable(result.take_insert_positions()),
        normals: toTransferable(result.take_insert_normals()),
        triangleCount: result.insert_triangles,
      };

      const data: MultiColorInlayPreviewData = {
        baseParts,
        insert,
        grooveFloorMm: result.groove_floor_mm,
        insertHeightMm: result.insert_height_mm,
        baseVolumeMm3: result.base_volume_mm3,
        insertVolumeMm3: result.insert_volume_mm3,
        widthMm: result.width_mm,
        depthMm: result.depth_mm,
        heightMm: result.height_mm,
        minElevationM: result.min_elevation_m,
        maxElevationM: result.max_elevation_m,
        totalTriangles: result.total_triangles,
        dfm: JSON.parse(result.dfm_json) as DfmMetrics,
        elapsedMs: performance.now() - started,
      };

      workerScope.postMessage(
        { type: "multicolor-result", requestId: msg.requestId, data },
        collectTransfers([...baseParts, insert]),
      );
    } finally {
      result.free();
    }
  } catch (err) {
    workerScope.postMessage({
      type: "error",
      requestId: msg.requestId,
      message: err instanceof Error ? err.message : String(err),
    });
  }
};
