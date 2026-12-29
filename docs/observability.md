# Observability & Telemetry

Ridge provides **opt-in, vendor-neutral observability** across both the Rust backend (`apps/server`) and the Svelte web application (`apps/web`) using standard **OpenTelemetry (OTLP/HTTP)** and **structured flat JSON logging**.

When `OTEL_EXPORTER_OTLP_ENDPOINT` is unset and `RIDGE_WEB_TELEMETRY_ENABLED` is `false` (the defaults), no OTLP exporters or background export threads are created on the server, and the web client downloads **0 bytes** of telemetry code.

---

## 1. Architecture Overview

- **Logs:** `ridge-server` writes logs to `stdout`. With `RIDGE_LOG_FORMAT=json` (default in the container image), each event is a single-line flat JSON object containing `timestamp`, `level`, `target`, `service`, `span`, `message`, structured fields, and — whenever inside an active OpenTelemetry span — top-level `trace_id` (32-hex) and `span_id` (16-hex) for log-to-trace correlation.
- **Traces (OTLP/HTTP Protobuf):** Exported to `{OTEL_EXPORTER_OTLP_ENDPOINT}/v1/traces` with gzip compression and `ParentBased(TraceIdRatioBased)` sampling. Incoming W3C `traceparent` / `tracestate` headers are extracted automatically so browser and proxy traces connect seamlessly to backend spans.
- **Metrics (OTLP/HTTP Protobuf):** Exported periodically to `{OTEL_EXPORTER_OTLP_ENDPOINT}/v1/metrics` with minimal low-cardinality Resource attributes (`service.name`, `service.version`, `deployment.environment.name`).
- **Web App Telemetry (Runtime Opt-In):** Once authenticated, `apps/web` requests `GET /api/telemetry/config` (unauthenticated and demo-mode sessions skip web telemetry completely). Only when `enabled` is `true` does the browser dynamically import the separate `otel` chunk (`@opentelemetry/sdk-trace` + `web-vitals`). Browser API calls inject W3C `traceparent` headers and relay traces/RUM events through authenticated same-origin endpoints on `ridge-server` so internal OTLP collectors never need public exposure.

---

## 2. Environment Variables

| Variable | Default | Description |
|---|---|---|
| `RUST_LOG` | `info,ridge_server=debug,ridge_core=debug,sqlx=warn` (`pretty`) / `info,sqlx=warn` (`json`) | Standard `tracing_subscriber::EnvFilter` directive. |
| `RIDGE_LOG_FORMAT` | `pretty` (`json` in Docker image) | Log format: `pretty` or `json`. |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | *(unset / disabled)* | Base URL of an OTLP/HTTP receiver (e.g. `http://otel-collector:4318`). Appends `/v1/traces` and `/v1/metrics`. |
| `OTEL_EXPORTER_OTLP_HEADERS` | *(empty)* | Optional comma-separated `key=value` headers sent to the OTLP collector. |
| `OTEL_SERVICE_NAME` | `ridge-server` | `service.name` Resource attribute for backend signals. |
| `RIDGE_DEPLOYMENT_ENV` | `development` | `deployment.environment.name` Resource attribute (fallback: `DEPLOYMENT_ENV`). |
| `OTEL_TRACES_SAMPLER_ARG` | `1.0` | Root trace sampling ratio in `0.0..=1.0` (fallback: `RIDGE_OTEL_SAMPLE_RATIO`). |
| `OTEL_METRIC_EXPORT_INTERVAL_MS` | `15000` | Metric push interval in milliseconds (`1000..=300000`). |
| `RIDGE_WEB_TELEMETRY_ENABLED` | `false` | Enables browser telemetry config + authenticated `/telemetry/*` ingestion endpoints. |
| `RIDGE_WEB_SERVICE_NAME` | `ridge-web` | `service.name` reported by the browser OpenTelemetry SDK. |
| `RIDGE_WEB_OTEL_SAMPLE_RATIO` | `OTEL_TRACES_SAMPLER_ARG` | Browser root trace sampling ratio in `0.0..=1.0`. |

---

## 3. HTTP & Noise Guardrails

- **Low-cardinality routes:** HTTP spans and metrics record Axum's `MatchedPath` template (e.g. `/routes/{id}/photos/{photo_id}`) rather than raw URI paths containing UUIDs. Unmatched requests are grouped under `unmatched`.
- **Health probes:** `/health` is excluded from OpenTelemetry traces and logged only at `TRACE`.
- **Tile proxy noise:** Successful (`2xx`) `/tiles/*` responses log at `DEBUG` while still emitting Prometheus metrics; `4xx`/`5xx` responses always log at `WARN`/`ERROR`.
- **Correlation headers:** Every HTTP response includes `x-request-id` (honoring sanitized incoming `x-request-id` or generating a UUID v7) and, when a trace is active, `x-trace-id`.
- **Authenticated web relay:** `GET /telemetry/config` is public and returns only non-sensitive client flags. `POST /telemetry/v1/traces` (max 256 KB, `application/json` or `application/x-protobuf`) and `POST /telemetry/events` (max 32 KB, max 20 events) require an authenticated session, pass CSRF checks, and enforce a per-user sliding-window rate limit (60 req/min).

---

## 4. Metric Catalog

### Backend HTTP & Domain Metrics
- `http.server.request.duration` (histogram, `s`): labels `http.request.method`, `http.route`, `http.response.status_code`
- `http.server.active_requests` (up-down counter): label `http.request.method`
- `ridge.routing.duration` (histogram, `s`) & `ridge.routing.requests` (counter): label `outcome` (`ok` | `error`)
- `ridge.dem.duration` (histogram, `s`) & `ridge.dem.requests` (counter): labels `source` (`gugik` | `hybrid` | `terrarium` | `unknown`), `outcome` (`ok` | `error`)
- `ridge.export.duration` (histogram, `s`), `ridge.export.total` (counter), `ridge.export.active` (up-down counter): labels `format` (`dem` | `3mf` | `stl` | `bundle`), `outcome` (`ok` | `rejected` | `error`)
- `ridge.jobs.duration` (histogram, `s`) & `ridge.jobs.total` (counter): labels `kind`, `outcome` (`succeeded` | `retry` | `failed`)
- `ridge.tile_cache.lookups` (counter): label `status` (`HIT-RAM` | `HIT-DISK` | `MISS` | `STALE`)
- `ridge.tile_cache.ram.entries` & `ridge.tile_cache.ram.bytes` (observable gauges)
- `ridge.db.pool.connections` (observable gauge): label `state` (`active` | `idle`)
- `ridge.ws.connections` (up-down counter)

### Browser RUM Metrics (when `RIDGE_WEB_TELEMETRY_ENABLED=true`)
- `ridge.web.vital.lcp`, `ridge.web.vital.inp`, `ridge.web.vital.fcp`, `ridge.web.vital.ttfb` (histograms, `ms`) and `ridge.web.vital.cls` (histogram, score): labels `route` (`map` | `studio` | `admin` | `auth` | `other`), `rating` (`good` | `needs-improvement` | `poor`)
- `ridge.web.errors` (counter): labels `kind` (`error` | `unhandledrejection` | `wasm`), `route`
- Browser errors are also emitted as structured backend logs with `source="web"` so they flow into your log aggregation pipeline alongside server logs.

---

## 5. JSON Log Schema Example

```json
{
  "timestamp": "2026-12-08T11:30:00.123456Z",
  "level": "INFO",
  "target": "ridge_server::routing::service",
  "service": "ridge-server",
  "span": "routing.calculate_route",
  "trace_id": "4bf92f3577b34da6a3ce929d0e0e4736",
  "span_id": "00f067aa0ba902b7",
  "message": "Route calculated",
  "distance_km": 14.2,
  "points": 512,
  "route_ms": 4,
  "elev_ms": 18,
  "ms": 22
}
```
