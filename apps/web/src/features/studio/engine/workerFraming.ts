import type {
  ColorOptions,
  InlayOptions,
  MaterialPalette,
  RouteDemData,
} from "../model/studioTypes";
import type {
  ExportWorkerResponseType,
  InlayExportPart,
  WorkerRequest,
  WorkerResponse,
} from "./workerTypes";

export interface TransferableWorkerFrame {
  message: WorkerResponse;
  transfer: Transferable[];
}

export type ExtractedExportResponse =
  | { ok: true; bytes: Uint8Array<ArrayBuffer> }
  | { ok: false; error: string };

/**
 * Ensures a `Uint8Array` owns a standalone `ArrayBuffer` (offset 0, full length)
 * so transferring it across a Worker boundary never detaches a shared or WASM buffer.
 */
export function toTransferableBytes(arr: Uint8Array): Uint8Array<ArrayBuffer> {
  if (
    arr.buffer instanceof ArrayBuffer &&
    arr.byteOffset === 0 &&
    arr.byteLength === arr.buffer.byteLength
  ) {
    return arr as Uint8Array<ArrayBuffer>;
  }
  const copy = new Uint8Array(new ArrayBuffer(arr.byteLength));
  copy.set(arr);
  return copy;
}

export function createToleranceTestRequest(
  requestId: number,
  options: InlayOptions,
): Extract<WorkerRequest, { type: "build-tolerance-test" }> {
  return {
    type: "build-tolerance-test",
    requestId,
    options,
  };
}

export function createExportStlPartRequest(
  requestId: number,
  part: InlayExportPart,
  options: InlayOptions,
  dem?: RouteDemData,
): Extract<WorkerRequest, { type: "export-stl-part" }> {
  return dem
    ? { type: "export-stl-part", requestId, part, options, dem }
    : { type: "export-stl-part", requestId, part, options };
}

export function createExport3mfRequest(
  requestId: number,
  routeName: string,
  options: InlayOptions,
  colors: ColorOptions,
  palette: MaterialPalette,
  dem?: RouteDemData,
): Extract<WorkerRequest, { type: "export-3mf" }> {
  return dem
    ? { type: "export-3mf", requestId, routeName, options, colors, palette, dem }
    : { type: "export-3mf", requestId, routeName, options, colors, palette };
}

export function createExportBundleRequest(
  requestId: number,
  routeName: string,
  multicolor: boolean,
  options: InlayOptions,
  colors: ColorOptions,
  palette: MaterialPalette,
  dem?: RouteDemData,
): Extract<WorkerRequest, { type: "export-bundle" }> {
  return dem
    ? {
        type: "export-bundle",
        requestId,
        routeName,
        multicolor,
        options,
        colors,
        palette,
        dem,
      }
    : {
        type: "export-bundle",
        requestId,
        routeName,
        multicolor,
        options,
        colors,
        palette,
      };
}

export function buildExportSuccessFrame(
  type: ExportWorkerResponseType,
  requestId: number,
  rawBytes: Uint8Array,
): TransferableWorkerFrame {
  const bytes = toTransferableBytes(rawBytes);
  const message: WorkerResponse =
    type === "tolerance-test-result"
      ? { type, requestId, stlBytes: bytes }
      : { type, requestId, bytes };
  return {
    message,
    transfer: [bytes.buffer],
  };
}

export function extractExportResponseBytes(
  msg: WorkerResponse,
  expectedType: ExportWorkerResponseType,
): ExtractedExportResponse {
  if (msg.type === "error") {
    return { ok: false, error: msg.message };
  }
  if (msg.type !== expectedType) {
    return {
      ok: false,
      error: `Nieoczekiwana odpowiedź workera WASM: ${msg.type}`,
    };
  }
  const raw = msg.type === "tolerance-test-result" ? msg.stlBytes : msg.bytes;
  return { ok: true, bytes: toTransferableBytes(raw) };
}
