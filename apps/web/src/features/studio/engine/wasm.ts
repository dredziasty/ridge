import { recordClientError, withSpan } from "@/shared/telemetry/hooks";
import type { ColorOptions, InlayOptions, RouteDemData } from "../model/studioTypes";
import type {
  InlayPreviewData,
  MaterialPartBuffers,
  MultiColorInlayPreviewData,
  PreviewQuality,
  WorkerRequest,
  WorkerResponse,
} from "./workerTypes";

export type {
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

interface PendingToleranceTest {
  resolve: (bytes: Uint8Array) => void;
  reject: (err: Error) => void;
}

let worker: Worker | null = null;
let nextRequestId = 1;
let activeJob: PendingJob | null = null;
let queuedJob: PendingJob | null = null;
const pendingToleranceTests = new Map<number, PendingToleranceTest>();

function getWorker(): Worker {
  if (!worker) {
    worker = new Worker(new URL("./worker.ts", import.meta.url), {
      type: "module",
    });
    worker.onmessage = (event: MessageEvent<WorkerResponse>) => {
      const msg = event.data;
      const testJob = pendingToleranceTests.get(msg.requestId);
      if (testJob) {
        pendingToleranceTests.delete(msg.requestId);
        if (msg.type === "tolerance-test-result") {
          testJob.resolve(msg.stlBytes);
        } else if (msg.type === "error") {
          testJob.reject(new Error(msg.message));
        }
        return;
      }

      const finished = activeJob;
      activeJob = null;

      if (finished && finished.request.requestId === msg.requestId) {
        if (msg.type === "error") {
          finished.reject(new Error(msg.message));
        } else if (msg.type === "inlay-result" || msg.type === "multicolor-result") {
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
      for (const job of pendingToleranceTests.values()) {
        job.reject(err);
      }
      pendingToleranceTests.clear();
    };
  }
  return worker;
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
): Promise<Uint8Array> {
  return withSpan("studio.wasm_tolerance_test", {}, () => {
    const requestId = nextRequestId++;
    return new Promise<Uint8Array>((resolve, reject) => {
      pendingToleranceTests.set(requestId, { resolve, reject });
      getWorker().postMessage({
        type: "build-tolerance-test",
        requestId,
        options,
      } satisfies WorkerRequest);
    });
  });
}
