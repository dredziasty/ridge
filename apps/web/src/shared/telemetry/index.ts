import { fetchWebTelemetryConfig } from "./telemetryApi";

let initialized = false;

/**
 * Queries runtime telemetry configuration from the backend and lazily loads the
 * OpenTelemetry Web SDK + Web Vitals collector ONLY when enabled.
 * Zero extra JS chunks are downloaded when disabled.
 */
export async function initWebTelemetry(): Promise<void> {
  if (initialized || typeof window === "undefined") return;
  initialized = true;

  const config = await fetchWebTelemetryConfig();
  if (!config?.enabled) {
    return;
  }

  try {
    const runtime = await import("./otelRuntime");
    runtime.startWebTelemetry(config);
  } catch {
    // Keep telemetry failures silent in production.
  }
}
