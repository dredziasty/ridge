import { recordClientError, withSpan } from "@/shared/telemetry/hooks";
import type {
  ColorOptions,
  InlayOptions,
  MaterialPalette,
  RouteDemData,
} from "../model/studioTypes";
import {
  createExport3mfRequest,
  createExportBundleRequest,
  createExportStlPartRequest,
  createToleranceTestRequest,
  extractExportResponseBytes,
} from "./workerFraming";
import type {
  ExportWorkerResponseType,
  InlayExportPart,
  InlayPreviewData,
  MaterialPartBuffers,
  MultiColorInlayPreviewData,
  PreviewQuality,
  WorkerRequest,
  WorkerResponse,
} from "./workerTypes";

export type {
  InlayExportPart,
  InlayPreviewData,
  MaterialPartBuffers,
  MultiColorInlayPreviewData,
  PreviewQuality,
};

interface PendingJob {
  request: WorkerRequest & { requestId: number };
  resolve: (
    value: InlayPreviewData | MultiColorInlayPreviewData | null,
  ) => void;
  reject: (err: Error) => void;
}

interface PendingBinaryExport {
  expectedType: ExportWorkerResponseType;
  resolve: (bytes: Uint8Array<ArrayBuffer>) => void;
  reject: (err: Error) => void;
}

let worker: Worker | null = null;
let nextRequestId = 1;
let activeJob: PendingJob | null = null;
let queuedJob: PendingJob | null = null;
let lastWorkerDem: RouteDemData | null = null;
const pendingExports = new Map<number, PendingBinaryExport>();

function getWorker(): Worker {
  if (!worker) {
    worker = new Worker(new URL("./worker.ts", import.meta.url), {
      type: "module",
    });
    if (lastWorkerDem) {
      worker.postMessage({
        type: "set-dem",
        dem: lastWorkerDem,
      } satisfies WorkerRequest);
    }
    worker.onmessage = (event: MessageEvent<WorkerResponse>) => {
      const msg = event.data;
      const exportJob = pendingExports.get(msg.requestId);
      if (exportJob) {
        pendingExports.delete(msg.requestId);
        const extracted = extractExportResponseBytes(
          msg,
          exportJob.expectedType,
        );
        if (extracted.ok) {
          exportJob.resolve(extracted.bytes);
        } else {
          exportJob.reject(new Error(extracted.error));
        }
        return;
      }

      const finished = activeJob;
      activeJob = null;

      if (finished && finished.request.requestId === msg.requestId) {
        if (msg.type === "error") {
          finished.reject(new Error(msg.message));
        } else if (
          msg.type === "inlay-result" ||
          msg.type === "multicolor-result"
        ) {
          finished.resolve(msg.data);
        }
      }

      flushQueue();
    };
    worker.onerror = (event) => {
      const err = new Error(event.message || "Błąd workera WASM");
      recordClientError("wasm", err, "worker.onerror");
      activeJob?.reject(err);
      activeJob = null;
      queuedJob?.reject(err);
      queuedJob = null;
      for (const job of pendingExports.values()) {
        job.reject(err);
      }
      pendingExports.clear();
      worker?.terminate();
      worker = null;
    };
  }
  return worker;
}

function runBinaryExport(
  expectedType: ExportWorkerResponseType,
  buildRequest: (requestId: number) => WorkerRequest,
): Promise<Uint8Array<ArrayBuffer>> {
  const requestId = nextRequestId++;
  return new Promise<Uint8Array<ArrayBuffer>>((resolve, reject) => {
    pendingExports.set(requestId, { expectedType, resolve, reject });
    getWorker().postMessage(buildRequest(requestId));
  });
}

function flushQueue() {
  if (activeJob || !queuedJob) return;
  activeJob = queuedJob;
  queuedJob = null;
  getWorker().postMessage(activeJob.request);
}

function enqueueLatest<T extends InlayPreviewData | MultiColorInlayPreviewData>(
  request: WorkerRequest & { requestId: number },
): Promise<T | null> {
  return new Promise<T | null>((resolve, reject) => {
    if (queuedJob) {
      // Newer slider tick supersedes queued work -> drop stale intermediate frame
      queuedJob.resolve(null);
    }
    queuedJob = {
      request,
      resolve: resolve as PendingJob["resolve"],
      reject,
    };
    flushQueue();
  });
}

export function setWorkerDem(dem: RouteDemData | null) {
  lastWorkerDem = dem;
  getWorker().postMessage({ type: "set-dem", dem } satisfies WorkerRequest);
}

export function generateInlayPreview(
  options: InlayOptions,
  quality: PreviewQuality = "full",
): Promise<InlayPreviewData | null> {
  return withSpan(
    "studio.wasm_inlay_preview",
    { "ridge.preview.quality": quality },
    () =>
      enqueueLatest<InlayPreviewData>({
        type: "build-inlay",
        requestId: nextRequestId++,
        quality,
        options,
      }),
  );
}

export function generateMultiColorInlayPreview(
  options: InlayOptions,
  colors: ColorOptions,
  quality: PreviewQuality = "full",
): Promise<MultiColorInlayPreviewData | null> {
  return withSpan(
    "studio.wasm_multicolor_preview",
    { "ridge.preview.quality": quality },
    () =>
      enqueueLatest<MultiColorInlayPreviewData>({
        type: "build-multicolor-inlay",
        requestId: nextRequestId++,
        quality,
        options,
        colors,
      }),
  );
}

export function generateToleranceTestStlWasm(
  options: InlayOptions,
): Promise<Uint8Array<ArrayBuffer>> {
  return withSpan("studio.wasm_tolerance_test", {}, () =>
    runBinaryExport("tolerance-test-result", (requestId) =>
      createToleranceTestRequest(requestId, options),
    ),
  );
}

export function exportInlayPartStlWasm(
  part: InlayExportPart,
  options: InlayOptions,
  dem?: RouteDemData,
): Promise<Uint8Array<ArrayBuffer>> {
  return withSpan(
    "studio.wasm_export_stl",
    { "ridge.export.part": part },
    () =>
      runBinaryExport("export-stl-part-result", (requestId) =>
        createExportStlPartRequest(requestId, part, options, dem),
      ),
  );
}

export function exportInlay3mfWasm(
  routeName: string,
  options: InlayOptions,
  colors: ColorOptions,
  palette: MaterialPalette,
  dem?: RouteDemData,
): Promise<Uint8Array<ArrayBuffer>> {
  return withSpan("studio.wasm_export_3mf", {}, () =>
    runBinaryExport("export-3mf-result", (requestId) =>
      createExport3mfRequest(
        requestId,
        routeName,
        options,
        colors,
        palette,
        dem,
      ),
    ),
  );
}

export function exportInlayBundleZipWasm(
  routeName: string,
  multicolor: boolean,
  options: InlayOptions,
  colors: ColorOptions,
  palette: MaterialPalette,
  dem?: RouteDemData,
): Promise<Uint8Array<ArrayBuffer>> {
  return withSpan(
    "studio.wasm_export_bundle",
    { "ridge.export.multicolor": multicolor },
    () =>
      runBinaryExport("export-bundle-result", (requestId) =>
        createExportBundleRequest(
          requestId,
          routeName,
          multicolor,
          options,
          colors,
          palette,
          dem,
        ),
      ),
  );
}
