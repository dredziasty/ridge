import { apiFetch } from "@/shared/api/apiClient";
import type { WebErrorKind, WebRouteBucket } from "./hooks";

export interface WebTelemetryConfig {
  enabled: boolean;
  serviceName: string;
  deploymentEnv: string;
  sampleRatio: number;
  tracesRelayEnabled: boolean;
}

interface WebTelemetryConfigDto {
  enabled: boolean;
  service_name: string;
  deployment_env: string;
  sample_ratio: number;
  traces_relay_enabled: boolean;
}

export type WebVitalName = "LCP" | "INP" | "CLS" | "FCP" | "TTFB";
export type WebVitalRating = "good" | "needs-improvement" | "poor";

export type WebTelemetryEventDto =
  | {
      type: "vital";
      name: WebVitalName;
      value: number;
      rating: WebVitalRating;
      route: WebRouteBucket;
    }
  | {
      type: "error";
      kind: WebErrorKind;
      route: WebRouteBucket;
      message: string;
      stack?: string;
      context?: string;
    };

function mapConfigFromDto(dto: WebTelemetryConfigDto): WebTelemetryConfig {
  return {
    enabled: Boolean(dto.enabled),
    serviceName: dto.service_name || "ridge-web",
    deploymentEnv: dto.deployment_env || "production",
    sampleRatio:
      typeof dto.sample_ratio === "number" && Number.isFinite(dto.sample_ratio)
        ? Math.min(1, Math.max(0, dto.sample_ratio))
        : 1,
    tracesRelayEnabled: Boolean(dto.traces_relay_enabled),
  };
}

export async function fetchWebTelemetryConfig(): Promise<WebTelemetryConfig | null> {
  try {
    const res = await apiFetch("/telemetry/config", { method: "GET" });
    if (!res.ok) return null;
    const dto = (await res.json()) as WebTelemetryConfigDto;
    return mapConfigFromDto(dto);
  } catch {
    return null;
  }
}

export async function sendWebTelemetryEvents(
  events: WebTelemetryEventDto[],
): Promise<void> {
  if (events.length === 0) return;
  try {
    await apiFetch("/telemetry/events", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ events }),
      keepalive: true,
    });
  } catch {
    // Telemetry is strictly best-effort and must never disrupt the user experience.
  }
}
