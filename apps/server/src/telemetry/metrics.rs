use opentelemetry::KeyValue;
use opentelemetry::global;
use opentelemetry::metrics::{Counter, Histogram, ObservableGauge, UpDownCounter};
use std::sync::{Arc, OnceLock};

const METER_NAME: &str = "ridge-server";

struct RidgeMetrics {
    http_duration: Histogram<f64>,
    http_active: UpDownCounter<i64>,
    routing_duration: Histogram<f64>,
    routing_requests: Counter<u64>,
    dem_duration: Histogram<f64>,
    dem_requests: Counter<u64>,
    export_duration: Histogram<f64>,
    export_total: Counter<u64>,
    export_active: UpDownCounter<i64>,
    jobs_duration: Histogram<f64>,
    jobs_total: Counter<u64>,
    tile_cache_lookups: Counter<u64>,
    ws_connections: UpDownCounter<i64>,
    web_vital_lcp: Histogram<f64>,
    web_vital_inp: Histogram<f64>,
    web_vital_cls: Histogram<f64>,
    web_vital_fcp: Histogram<f64>,
    web_vital_ttfb: Histogram<f64>,
    web_errors: Counter<u64>,
}

static METRICS: OnceLock<RidgeMetrics> = OnceLock::new();
static RUNTIME_GAUGES: OnceLock<(
    ObservableGauge<u64>,
    ObservableGauge<u64>,
    ObservableGauge<u64>,
)> = OnceLock::new();

fn instruments() -> &'static RidgeMetrics {
    METRICS.get_or_init(|| {
        let meter = global::meter(METER_NAME);
        RidgeMetrics {
            http_duration: meter
                .f64_histogram("http.server.request.duration")
                .with_description("Duration of HTTP server requests")
                .with_unit("s")
                .with_boundaries(vec![
                    0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0, 10.0, 30.0,
                ])
                .build(),
            http_active: meter
                .i64_up_down_counter("http.server.active_requests")
                .with_description("Number of active in-flight HTTP requests")
                .build(),
            routing_duration: meter
                .f64_histogram("ridge.routing.duration")
                .with_description("Route calculation duration including elevation profile")
                .with_unit("s")
                .with_boundaries(vec![0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0])
                .build(),
            routing_requests: meter
                .u64_counter("ridge.routing.requests")
                .with_description("Total route calculation requests")
                .build(),
            dem_duration: meter
                .f64_histogram("ridge.dem.duration")
                .with_description("DEM elevation sampling duration")
                .with_unit("s")
                .with_boundaries(vec![0.01, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0, 10.0, 30.0])
                .build(),
            dem_requests: meter
                .u64_counter("ridge.dem.requests")
                .with_description("Total DEM elevation sampling requests by source and outcome")
                .build(),
            export_duration: meter
                .f64_histogram("ridge.export.duration")
                .with_description("3D terrain export generation duration")
                .with_unit("s")
                .with_boundaries(vec![0.1, 0.5, 1.0, 2.5, 5.0, 10.0, 30.0, 60.0, 120.0])
                .build(),
            export_total: meter
                .u64_counter("ridge.export.total")
                .with_description("Total 3D terrain exports by format and outcome")
                .build(),
            export_active: meter
                .i64_up_down_counter("ridge.export.active")
                .with_description("Active in-flight 3D terrain exports")
                .build(),
            jobs_duration: meter
                .f64_histogram("ridge.jobs.duration")
                .with_description("Background job execution duration")
                .with_unit("s")
                .with_boundaries(vec![0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0, 10.0, 30.0, 60.0])
                .build(),
            jobs_total: meter
                .u64_counter("ridge.jobs.total")
                .with_description("Total background jobs processed by kind and outcome")
                .build(),
            tile_cache_lookups: meter
                .u64_counter("ridge.tile_cache.lookups")
                .with_description("Tile cache lookups by cache status")
                .build(),
            ws_connections: meter
                .i64_up_down_counter("ridge.ws.connections")
                .with_description("Active realtime WebSocket client connections")
                .build(),
            web_vital_lcp: meter
                .f64_histogram("ridge.web.vital.lcp")
                .with_description("Browser Largest Contentful Paint")
                .with_unit("ms")
                .with_boundaries(vec![500.0, 1000.0, 1800.0, 2500.0, 4000.0, 6000.0, 10000.0])
                .build(),
            web_vital_inp: meter
                .f64_histogram("ridge.web.vital.inp")
                .with_description("Browser Interaction to Next Paint")
                .with_unit("ms")
                .with_boundaries(vec![50.0, 100.0, 200.0, 300.0, 500.0, 1000.0, 2000.0])
                .build(),
            web_vital_cls: meter
                .f64_histogram("ridge.web.vital.cls")
                .with_description("Browser Cumulative Layout Shift score")
                .with_boundaries(vec![0.01, 0.05, 0.1, 0.25, 0.5, 1.0])
                .build(),
            web_vital_fcp: meter
                .f64_histogram("ridge.web.vital.fcp")
                .with_description("Browser First Contentful Paint")
                .with_unit("ms")
                .with_boundaries(vec![300.0, 600.0, 1000.0, 1800.0, 3000.0, 5000.0])
                .build(),
            web_vital_ttfb: meter
                .f64_histogram("ridge.web.vital.ttfb")
                .with_description("Browser Time to First Byte")
                .with_unit("ms")
                .with_boundaries(vec![50.0, 100.0, 200.0, 500.0, 800.0, 1800.0, 3000.0])
                .build(),
            web_errors: meter
                .u64_counter("ridge.web.errors")
                .with_description("Total uncaught browser errors by kind and route")
                .build(),
        }
    })
}

/// Registers observable runtime gauges for PostgreSQL pool connections and RAM tile cache usage.
/// Call once after `telemetry::init` has installed the global meter provider.
pub fn register_runtime_gauges<FDb, FCache>(db_pool_snapshot: FDb, tile_cache_ram_snapshot: FCache)
where
    FDb: Fn() -> (u64, u64) + Send + Sync + 'static,
    FCache: Fn() -> (u64, u64) + Send + Sync + 'static,
{
    let db_snap = Arc::new(db_pool_snapshot);
    let cache_snap_entries = Arc::new(tile_cache_ram_snapshot);
    let cache_snap_bytes = Arc::clone(&cache_snap_entries);

    let _ = RUNTIME_GAUGES.get_or_init(|| {
        let meter = global::meter(METER_NAME);

        let db_gauge = meter
            .u64_observable_gauge("ridge.db.pool.connections")
            .with_description("PostgreSQL connection pool counts by state")
            .with_callback(move |observer| {
                let (total, idle) = db_snap();
                let active = total.saturating_sub(idle);
                observer.observe(active, &[KeyValue::new("state", "active")]);
                observer.observe(idle, &[KeyValue::new("state", "idle")]);
            })
            .build();

        let ram_entries_gauge = meter
            .u64_observable_gauge("ridge.tile_cache.ram.entries")
            .with_description("Approximate entries in the in-memory tile cache")
            .with_callback(move |observer| {
                let (entries, _) = cache_snap_entries();
                observer.observe(entries, &[]);
            })
            .build();

        let ram_bytes_gauge = meter
            .u64_observable_gauge("ridge.tile_cache.ram.bytes")
            .with_description("Approximate bytes occupied by the in-memory tile cache")
            .with_unit("By")
            .with_callback(move |observer| {
                let (_, bytes) = cache_snap_bytes();
                observer.observe(bytes, &[]);
            })
            .build();

        (db_gauge, ram_entries_gauge, ram_bytes_gauge)
    });
}

pub(crate) struct ActiveHttpRequestGuard {
    method: String,
}

impl ActiveHttpRequestGuard {
    pub(crate) fn enter(method: &str) -> Self {
        instruments()
            .http_active
            .add(1, &[KeyValue::new("http.request.method", method.to_string())]);
        Self {
            method: method.to_string(),
        }
    }
}

impl Drop for ActiveHttpRequestGuard {
    fn drop(&mut self) {
        instruments().http_active.add(
            -1,
            &[KeyValue::new("http.request.method", self.method.clone())],
        );
    }
}

pub(crate) fn record_http_request(method: &str, route: &str, status: u16, duration_secs: f64) {
    instruments().http_duration.record(
        duration_secs,
        &[
            KeyValue::new("http.request.method", method.to_string()),
            KeyValue::new("http.route", route.to_string()),
            KeyValue::new("http.response.status_code", i64::from(status)),
        ],
    );
}

pub fn record_route_calculation(duration_secs: f64, outcome: &'static str) {
    let attrs = [KeyValue::new("outcome", outcome)];
    instruments().routing_duration.record(duration_secs, &attrs);
    instruments().routing_requests.add(1, &attrs);
}

pub fn record_dem_sample(source: &'static str, duration_secs: f64, outcome: &'static str) {
    let attrs = [
        KeyValue::new("source", source),
        KeyValue::new("outcome", outcome),
    ];
    instruments().dem_duration.record(duration_secs, &attrs);
    instruments().dem_requests.add(1, &attrs);
}

pub struct ExportMetricGuard {
    format: &'static str,
}

impl ExportMetricGuard {
    pub fn enter(format: &'static str) -> Self {
        instruments()
            .export_active
            .add(1, &[KeyValue::new("format", format)]);
        Self { format }
    }
}

impl Drop for ExportMetricGuard {
    fn drop(&mut self) {
        instruments()
            .export_active
            .add(-1, &[KeyValue::new("format", self.format)]);
    }
}

pub fn record_export(format: &'static str, duration_secs: f64, outcome: &'static str) {
    let attrs = [
        KeyValue::new("format", format),
        KeyValue::new("outcome", outcome),
    ];
    instruments().export_duration.record(duration_secs, &attrs);
    instruments().export_total.add(1, &attrs);
}

pub fn record_job_execution(kind: &str, duration_secs: f64, outcome: &'static str) {
    let attrs = [
        KeyValue::new("kind", kind.to_string()),
        KeyValue::new("outcome", outcome),
    ];
    instruments().jobs_duration.record(duration_secs, &attrs);
    instruments().jobs_total.add(1, &attrs);
}

pub fn record_tile_cache_lookup(status: &'static str) {
    instruments()
        .tile_cache_lookups
        .add(1, &[KeyValue::new("status", status)]);
}

pub struct WsConnectionGuard;

impl WsConnectionGuard {
    pub fn enter() -> Self {
        instruments().ws_connections.add(1, &[]);
        Self
    }
}

impl Drop for WsConnectionGuard {
    fn drop(&mut self) {
        instruments().ws_connections.add(-1, &[]);
    }
}

pub fn record_web_vital(name: &'static str, route: &'static str, rating: &'static str, value: f64) {
    let attrs = [
        KeyValue::new("route", route),
        KeyValue::new("rating", rating),
    ];
    let m = instruments();
    match name {
        "LCP" => m.web_vital_lcp.record(value, &attrs),
        "INP" => m.web_vital_inp.record(value, &attrs),
        "CLS" => m.web_vital_cls.record(value, &attrs),
        "FCP" => m.web_vital_fcp.record(value, &attrs),
        "TTFB" => m.web_vital_ttfb.record(value, &attrs),
        _ => {}
    }
}

pub fn record_web_error(kind: &'static str, route: &'static str) {
    instruments().web_errors.add(
        1,
        &[
            KeyValue::new("kind", kind),
            KeyValue::new("route", route),
        ],
    );
}
