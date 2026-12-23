import init, {
  build_inlay_preview,
  build_multicolor_inlay_preview,
  build_tolerance_test_stl,
  export_inlay_3mf,
  export_inlay_bundle_zip,
  export_inlay_part_stl,
} from "../../../lib/wasm/ridge-stl/ridge_stl_wasm.js";
import type { RouteDemData } from "../model/studioTypes";
import type { DfmMetrics } from "./dfm";
import { downsampleDem } from "./demDownsample";
import { buildExportSuccessFrame } from "./workerFraming";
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

function postError(requestId: number, err: unknown) {
  workerScope.postMessage({
    type: "error",
    requestId,
    message: err instanceof Error ? err.message : String(err),
  });
}

async function handleExportCommand(
  msg: Extract<
    WorkerRequest,
    { type: "export-stl-part" | "export-3mf" | "export-bundle" }
  >,
) {
  const dem = msg.dem ?? fullDem;
  if (!dem) {
    postError(msg.requestId, "Brak danych DEM w workerze");
    return;
  }

  try {
    await ensureWasmReady();
    if (msg.type === "export-stl-part") {
      const raw = export_inlay_part_stl(
        dem.cols,
        dem.rows,
        dem.widthM,
        dem.depthM,
        dem.elevationsM,
        dem.routeXyM,
        msg.part,
        JSON.stringify(msg.options),
      );
      const frame = buildExportSuccessFrame(
        "export-stl-part-result",
        msg.requestId,
        raw,
      );
      workerScope.postMessage(frame.message, frame.transfer);
      return;
    }

    if (msg.type === "export-3mf") {
      const raw = export_inlay_3mf(
        dem.cols,
        dem.rows,
        dem.widthM,
        dem.depthM,
        dem.elevationsM,
        dem.routeXyM,
        dem.waterMask ?? EMPTY_WATER_MASK,
        msg.routeName,
        JSON.stringify(msg.options),
        JSON.stringify(msg.colors),
        JSON.stringify(msg.palette),
      );
      const frame = buildExportSuccessFrame(
        "export-3mf-result",
        msg.requestId,
        raw,
      );
      workerScope.postMessage(frame.message, frame.transfer);
      return;
    }

    const raw = export_inlay_bundle_zip(
      dem.cols,
      dem.rows,
      dem.widthM,
      dem.depthM,
      dem.elevationsM,
      dem.routeXyM,
      dem.waterMask ?? EMPTY_WATER_MASK,
      msg.routeName,
      msg.multicolor,
      JSON.stringify(msg.options),
      JSON.stringify(msg.colors),
      JSON.stringify(msg.palette),
    );
    const frame = buildExportSuccessFrame(
      "export-bundle-result",
      msg.requestId,
      raw,
    );
    workerScope.postMessage(frame.message, frame.transfer);
  } catch (err) {
    postError(msg.requestId, err);
  }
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
      const frame = buildExportSuccessFrame(
        "tolerance-test-result",
        msg.requestId,
        raw,
      );
      workerScope.postMessage(frame.message, frame.transfer);
    } catch (err) {
      postError(msg.requestId, err);
    }
    return;
  }

  if (
    msg.type === "export-stl-part" ||
    msg.type === "export-3mf" ||
    msg.type === "export-bundle"
  ) {
    await handleExportCommand(msg);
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
