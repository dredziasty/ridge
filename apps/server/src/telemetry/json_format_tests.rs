use super::OtelJsonFormat;
use opentelemetry::Context;
use opentelemetry::trace::TracerProvider as _;
use opentelemetry_sdk::error::OTelSdkResult;
use opentelemetry_sdk::trace::{SdkTracerProvider, Span, SpanData, SpanProcessor};
use serde_json::Value;
use std::io;
use std::sync::{Arc, Mutex, OnceLock};
use tracing_subscriber::{fmt::MakeWriter, layer::SubscriberExt};

#[derive(Debug)]
struct TestSpanProcessor;

impl SpanProcessor for TestSpanProcessor {
    fn on_start(&self, _span: &mut Span, _cx: &Context) {}
    fn on_end(&self, _span: SpanData) {}
    fn force_flush(&self) -> OTelSdkResult {
        Ok(())
    }
    fn shutdown_with_timeout(&self, _timeout: std::time::Duration) -> OTelSdkResult {
        Ok(())
    }
}

#[derive(Clone, Default)]
struct BufferWriter {
    buf: Arc<Mutex<Vec<u8>>>,
}

impl BufferWriter {
    fn take_lines(&self) -> Vec<String> {
        let mut guard = self.buf.lock().unwrap();
        let text = String::from_utf8_lossy(&guard).into_owned();
        guard.clear();
        text.lines().map(ToString::to_string).collect()
    }
}

struct GuardWriter(Arc<Mutex<Vec<u8>>>);

impl io::Write for GuardWriter {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        self.0.lock().unwrap().extend_from_slice(buf);
        Ok(buf.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

impl<'a> MakeWriter<'a> for BufferWriter {
    type Writer = GuardWriter;

    fn make_writer(&'a self) -> Self::Writer {
        GuardWriter(Arc::clone(&self.buf))
    }
}

#[test]
fn emits_flat_json_without_trace_ids_when_no_otel_layer() {
    let writer = BufferWriter::default();
    let weak_dispatch = Arc::new(OnceLock::new());
    let fmt_layer = tracing_subscriber::fmt::layer()
        .event_format(OtelJsonFormat::new(
            "ridge-test",
            Arc::clone(&weak_dispatch),
        ))
        .with_writer(writer.clone());
    let subscriber = tracing_subscriber::registry().with(fmt_layer);
    let dispatch = tracing::Dispatch::new(subscriber);
    let _ = weak_dispatch.set(dispatch.downgrade());

    tracing::dispatcher::with_default(&dispatch, || {
        tracing::info!(distance_km = 12.5, points = 42, "Route calculated");
    });

    let lines = writer.take_lines();
    assert_eq!(lines.len(), 1);
    let parsed: Value = serde_json::from_str(&lines[0]).expect("valid JSON log line");
    assert_eq!(parsed["level"], "INFO");
    assert_eq!(parsed["service"], "ridge-test");
    assert_eq!(parsed["message"], "Route calculated");
    assert_eq!(parsed["distance_km"], 12.5);
    assert_eq!(parsed["points"], 42);
    assert!(parsed.get("trace_id").is_none());
    assert!(parsed.get("span_id").is_none());
    assert!(parsed["timestamp"].as_str().unwrap().ends_with('Z'));
}

#[test]
fn injects_trace_id_and_span_id_across_nested_spans() {
    let writer = BufferWriter::default();
    let weak_dispatch = Arc::new(OnceLock::new());
    let provider = SdkTracerProvider::builder()
        .with_span_processor(TestSpanProcessor)
        .build();
    let tracer = provider.tracer("ridge-test");
    let otel_layer = tracing_opentelemetry::layer().with_tracer(tracer);
    let fmt_layer = tracing_subscriber::fmt::layer()
        .event_format(OtelJsonFormat::new(
            "ridge-test",
            Arc::clone(&weak_dispatch),
        ))
        .with_writer(writer.clone());
    let subscriber = tracing_subscriber::registry()
        .with(otel_layer)
        .with(fmt_layer);
    let dispatch = tracing::Dispatch::new(subscriber);
    let _ = weak_dispatch.set(dispatch.downgrade());

    tracing::dispatcher::with_default(&dispatch, || {
        let root = tracing::info_span!("http_request");
        let _root_guard = root.enter();
        let child = tracing::info_span!("routing.calculate_route");
        let _child_guard = child.enter();
        tracing::info!("Nested event");
    });

    let lines = writer.take_lines();
    assert_eq!(lines.len(), 1);
    let parsed: Value = serde_json::from_str(&lines[0]).expect("valid JSON log line");
    assert_eq!(parsed["span"], "routing.calculate_route");
    let trace_id = parsed["trace_id"].as_str().expect("trace_id present");
    let span_id = parsed["span_id"].as_str().expect("span_id present");
    assert_eq!(trace_id.len(), 32);
    assert_eq!(span_id.len(), 16);
    assert_ne!(trace_id, "00000000000000000000000000000000");
    assert_ne!(span_id, "0000000000000000");

    let _ = provider.shutdown();
}
