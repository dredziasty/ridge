import { context, SpanStatusCode, trace } from "@opentelemetry/api";
import { OTLPTraceExporter } from "@opentelemetry/exporter-trace-otlp-http";
import { resourceFromAttributes } from "@opentelemetry/resources";
import {
  BatchSpanProcessor,
  ParentBasedSampler,
  StackContextManager,
  TraceIdRatioBasedSampler,
  TracerProvider,
} from "@opentelemetry/sdk-trace";
import { ATTR_SERVICE_NAME } from "@opentelemetry/semantic-conventions";
import { onCLS, onFCP, onINP, onLCP, onTTFB, type Metric } from "web-vitals";
import { API_URL } from "@/shared/api/apiClient";
import {
  normalizeRouteBucket,
  registerTelemetryHooks,
  type ActiveSpanHandle,
  type SpanAttributes,
  type WebErrorKind,
} from "./hooks";
import {
  sendWebTelemetryEvents,
  type WebTelemetryConfig,
  type WebTelemetryEventDto,
  type WebVitalName,
} from "./telemetryApi";

const FLUSH_INTERVAL_MS = 5_000;
const MAX_BATCH_SIZE = 20;
const MAX_ERRORS_PER_SESSION = 40;

let started = false;

export function startWebTelemetry(config: WebTelemetryConfig): void {
  if (started) return;
  started = true;

  const spanProcessors = config.tracesRelayEnabled
    ? [
        new BatchSpanProcessor({
          exporter: new OTLPTraceExporter({
            url: `${API_URL}/telemetry/v1/traces`,
            headers: {
              "X-Requested-With": "ridge",
            },
          }),
          maxExportBatchSize: 32,
          scheduledDelayMillis: 5_000,
        }),
      ]
    : [];

  const provider = new TracerProvider({
    resource: resourceFromAttributes({
      [ATTR_SERVICE_NAME]: config.serviceName,
      "deployment.environment.name": config.deploymentEnv,
    }),
    sampler: new ParentBasedSampler({
      root: new TraceIdRatioBasedSampler(config.sampleRatio),
    }),
    spanProcessors,
  });

  const contextManager = new StackContextManager().enable();
  context.setGlobalContextManager(contextManager);
  trace.setGlobalTracerProvider(provider);

  const tracer = provider.getTracer(config.serviceName);
  const queue = createEventQueue();

  registerTelemetryHooks({
    async withSpan<T>(
      name: string,
      attributes: SpanAttributes,
      fn: (handle: ActiveSpanHandle) => Promise<T>,
    ): Promise<T> {
      return tracer.startActiveSpan(name, async (span) => {
        for (const [key, val] of Object.entries(attributes)) {
          if (val !== undefined) {
            span.setAttribute(key, val);
          }
        }
        const handle: ActiveSpanHandle = {
          setAttribute(key, value) {
            span.setAttribute(key, value);
          },
          recordError(err) {
            const errorObj = err instanceof Error ? err : new Error(String(err));
            span.recordException(errorObj);
            span.setStatus({
              code: SpanStatusCode.ERROR,
              message: errorObj.message,
            });
          },
        };
        try {
          return await fn(handle);
        } catch (err) {
          handle.recordError(err);
          throw err;
        } finally {
          span.end();
        }
      });
    },

    injectTraceHeaders(headers: Headers): void {
      if (headers.has("traceparent")) return;
      const activeSpan = trace.getActiveSpan();
      if (!activeSpan) return;
      const sc = activeSpan.spanContext();
      if (!sc.traceId || !sc.spanId) return;
      const flags = (sc.traceFlags & 1) === 1 ? "01" : "00";
      headers.set("traceparent", `00-${sc.traceId}-${sc.spanId}-${flags}`);
    },

    recordClientError(kind: WebErrorKind, err: unknown, ctx?: string): void {
      queue.enqueueError(kind, err, ctx);
    },
  });

  attachWebVitals(queue);
  attachGlobalErrorListeners(queue);
}

function createEventQueue() {
  let pending: WebTelemetryEventDto[] = [];
  let flushTimer: number | null = null;
  let errorCount = 0;

  function flush(): void {
    if (flushTimer !== null) {
      window.clearTimeout(flushTimer);
      flushTimer = null;
    }
    if (pending.length === 0) return;
    const batch = pending.splice(0, MAX_BATCH_SIZE);
    void sendWebTelemetryEvents(batch);
    if (pending.length > 0) {
      scheduleFlush();
    }
  }

  function scheduleFlush(): void {
    if (flushTimer !== null) return;
    flushTimer = window.setTimeout(flush, FLUSH_INTERVAL_MS);
  }

  function push(event: WebTelemetryEventDto): void {
    pending.push(event);
    if (pending.length >= MAX_BATCH_SIZE) {
      flush();
    } else {
      scheduleFlush();
    }
  }

  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "hidden") {
      flush();
    }
  });

  return {
    enqueueVital(name: WebVitalName, metric: Metric): void {
      push({
        type: "vital",
        name,
        value: metric.value,
        rating: metric.rating,
        route: normalizeRouteBucket(window.location.pathname),
      });
    },

    enqueueError(kind: WebErrorKind, err: unknown, ctx?: string): void {
      if (errorCount >= MAX_ERRORS_PER_SESSION) return;
      errorCount += 1;
      const errorObj = err instanceof Error ? err : null;
      const message = (errorObj?.message ?? String(err ?? "Unknown error")).slice(
        0,
        512,
      );
      const stack = errorObj?.stack?.slice(0, 1500);
      push({
        type: "error",
        kind,
        route: normalizeRouteBucket(window.location.pathname),
        message,
        ...(stack ? { stack } : {}),
        ...(ctx ? { context: ctx.slice(0, 128) } : {}),
      });
    },
  };
}

function attachWebVitals(queue: ReturnType<typeof createEventQueue>): void {
  onLCP((m) => queue.enqueueVital("LCP", m));
  onINP((m) => queue.enqueueVital("INP", m));
  onCLS((m) => queue.enqueueVital("CLS", m));
  onFCP((m) => queue.enqueueVital("FCP", m));
  onTTFB((m) => queue.enqueueVital("TTFB", m));
}

function attachGlobalErrorListeners(
  queue: ReturnType<typeof createEventQueue>,
): void {
  window.addEventListener("error", (event: ErrorEvent) => {
    const err = event.error ?? event.message ?? "Script error";
    const source = event.filename
      ? `${event.filename.split("/").pop()}:${event.lineno}`
      : undefined;
    queue.enqueueError("error", err, source);
  });

  window.addEventListener(
    "unhandledrejection",
    (event: PromiseRejectionEvent) => {
      queue.enqueueError("unhandledrejection", event.reason, "promise");
    },
  );
}
