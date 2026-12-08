use super::config::{LogFormat, TelemetryConfig};
use super::json_format::OtelJsonFormat;
use opentelemetry::KeyValue;
use opentelemetry::global;
use opentelemetry::trace::TracerProvider as _;
use opentelemetry_otlp::{
    Compression, MetricExporter, Protocol, SpanExporter, WithExportConfig, WithHttpConfig,
};
use opentelemetry_sdk::{
    Resource,
    metrics::{PeriodicReader, SdkMeterProvider},
    propagation::TraceContextPropagator,
    trace::{Sampler, SdkTracerProvider},
};
use opentelemetry_semantic_conventions::{
    attribute::DEPLOYMENT_ENVIRONMENT_NAME,
    resource::{SERVICE_NAME, SERVICE_VERSION},
};
use std::sync::{Arc, OnceLock};
use tracing_subscriber::{EnvFilter, Registry, layer::SubscriberExt, util::SubscriberInitExt};

const DEFAULT_FILTER_PRETTY: &str = "info,ridge_server=debug,ridge_core=debug,sqlx=warn";
const DEFAULT_FILTER_JSON: &str = "info,sqlx=warn";

/// Holds active OpenTelemetry providers so they can be flushed cleanly during graceful shutdown.
pub struct TelemetryGuard {
    tracer_provider: Option<SdkTracerProvider>,
    meter_provider: Option<SdkMeterProvider>,
}

impl TelemetryGuard {
    pub fn shutdown(mut self) {
        self.shutdown_inner();
    }

    fn shutdown_inner(&mut self) {
        if let Some(provider) = self.tracer_provider.take()
            && let Err(err) = provider.shutdown()
        {
            eprintln!("Failed to shut down OpenTelemetry tracer provider: {err}");
        }
        if let Some(provider) = self.meter_provider.take()
            && let Err(err) = provider.shutdown()
        {
            eprintln!("Failed to shut down OpenTelemetry meter provider: {err}");
        }
    }
}

impl Drop for TelemetryGuard {
    fn drop(&mut self) {
        self.shutdown_inner();
    }
}

pub fn init(config: &TelemetryConfig) -> TelemetryGuard {
    global::set_text_map_propagator(TraceContextPropagator::new());

    let default_filter = match config.log_format {
        LogFormat::Json => DEFAULT_FILTER_JSON,
        LogFormat::Pretty => DEFAULT_FILTER_PRETTY,
    };
    let env_filter =
        EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new(default_filter));

    let (tracer_provider, meter_provider) = if config.otlp_endpoint.is_some() {
        let resource = build_resource(config);
        let tracer = build_tracer_provider(config, resource.clone());
        let meter = build_meter_provider(config, resource);
        (tracer, meter)
    } else {
        (None, None)
    };

    if let Some(ref provider) = tracer_provider {
        global::set_tracer_provider(provider.clone());
    }
    if let Some(ref provider) = meter_provider {
        global::set_meter_provider(provider.clone());
    }

    let otel_layer = tracer_provider.as_ref().map(|provider| {
        let tracer = provider.tracer(config.service_name.clone());
        tracing_opentelemetry::layer().with_tracer(tracer)
    });

    match config.log_format {
        LogFormat::Json => {
            let weak_dispatch = Arc::new(OnceLock::new());
            let fmt_layer = tracing_subscriber::fmt::layer().event_format(OtelJsonFormat::new(
                config.service_name.clone(),
                Arc::clone(&weak_dispatch),
            ));
            let subscriber = Registry::default()
                .with(env_filter)
                .with(otel_layer)
                .with(fmt_layer);
            let dispatch = tracing::Dispatch::new(subscriber);
            let _ = weak_dispatch.set(dispatch.downgrade());
            tracing::dispatcher::set_global_default(dispatch)
                .expect("Failed to install global tracing subscriber");
        }
        LogFormat::Pretty => {
            let fmt_layer = tracing_subscriber::fmt::layer();
            Registry::default()
                .with(env_filter)
                .with(otel_layer)
                .with(fmt_layer)
                .init();
        }
    }

    tracing::info!(
        log_format = ?config.log_format,
        deployment_env = %config.deployment_env,
        otlp_enabled = tracer_provider.is_some(),
        web_telemetry_enabled = config.web_telemetry_enabled,
        "Telemetry initialized"
    );

    TelemetryGuard {
        tracer_provider,
        meter_provider,
    }
}

fn build_resource(config: &TelemetryConfig) -> Resource {
    Resource::builder()
        .with_attributes([
            KeyValue::new(SERVICE_NAME, config.service_name.clone()),
            KeyValue::new(SERVICE_VERSION, env!("CARGO_PKG_VERSION")),
            KeyValue::new(DEPLOYMENT_ENVIRONMENT_NAME, config.deployment_env.clone()),
        ])
        .build()
}

fn build_tracer_provider(
    config: &TelemetryConfig,
    resource: Resource,
) -> Option<SdkTracerProvider> {
    let endpoint = config.otlp_traces_url()?;
    let mut builder = SpanExporter::builder()
        .with_http()
        .with_protocol(Protocol::HttpBinary)
        .with_endpoint(endpoint)
        .with_compression(Compression::Gzip);

    if !config.otlp_headers.is_empty() {
        builder = builder.with_headers(config.otlp_headers.clone());
    }

    match builder.build() {
        Ok(exporter) => {
            let sampler = Sampler::ParentBased(Box::new(Sampler::TraceIdRatioBased(
                config.trace_sample_ratio,
            )));
            Some(
                SdkTracerProvider::builder()
                    .with_batch_exporter(exporter)
                    .with_sampler(sampler)
                    .with_resource(resource)
                    .build(),
            )
        }
        Err(err) => {
            eprintln!("Failed to initialize OpenTelemetry trace exporter: {err}");
            None
        }
    }
}

fn build_meter_provider(config: &TelemetryConfig, resource: Resource) -> Option<SdkMeterProvider> {
    let endpoint = config.otlp_metrics_url()?;
    let mut builder = MetricExporter::builder()
        .with_http()
        .with_protocol(Protocol::HttpBinary)
        .with_endpoint(endpoint)
        .with_compression(Compression::Gzip);

    if !config.otlp_headers.is_empty() {
        builder = builder.with_headers(config.otlp_headers.clone());
    }

    match builder.build() {
        Ok(exporter) => {
            let reader = PeriodicReader::builder(exporter)
                .with_interval(config.metric_export_interval)
                .build();
            Some(
                SdkMeterProvider::builder()
                    .with_reader(reader)
                    .with_resource(resource)
                    .build(),
            )
        }
        Err(err) => {
            eprintln!("Failed to initialize OpenTelemetry metric exporter: {err}");
            None
        }
    }
}
