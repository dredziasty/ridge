use chrono::Utc;
use opentelemetry::trace::TraceContextExt;
use serde_json::{Map, Value};
use std::fmt;
use std::sync::{Arc, OnceLock};
use tracing::{Event, Subscriber, dispatcher::WeakDispatch, field::Visit};
use tracing_subscriber::{
    fmt::{FmtContext, FormatEvent, FormatFields, format::Writer},
    registry::LookupSpan,
};

/// Flat, single-line JSON log formatter designed for container log collectors (e.g. Loki/Vector).
/// Automatically injects active OpenTelemetry `trace_id` and `span_id` on every event across nested spans.
#[derive(Clone)]
pub struct OtelJsonFormat {
    service_name: String,
    dispatch: Arc<OnceLock<WeakDispatch>>,
}

impl OtelJsonFormat {
    pub fn new(service_name: impl Into<String>, dispatch: Arc<OnceLock<WeakDispatch>>) -> Self {
        Self {
            service_name: service_name.into(),
            dispatch,
        }
    }
}

impl<S, N> FormatEvent<S, N> for OtelJsonFormat
where
    S: Subscriber + for<'a> LookupSpan<'a>,
    N: for<'a> FormatFields<'a> + 'static,
{
    fn format_event(
        &self,
        ctx: &FmtContext<'_, S, N>,
        mut writer: Writer<'_>,
        event: &Event<'_>,
    ) -> fmt::Result {
        let meta = event.metadata();
        let mut obj = Map::with_capacity(16);

        obj.insert(
            "timestamp".to_string(),
            Value::String(Utc::now().to_rfc3339_opts(chrono::SecondsFormat::Micros, true)),
        );
        obj.insert("level".to_string(), Value::String(meta.level().to_string()));
        obj.insert(
            "target".to_string(),
            Value::String(meta.target().to_string()),
        );
        obj.insert(
            "service".to_string(),
            Value::String(self.service_name.clone()),
        );

        if let Some(scope) = ctx.event_scope()
            && let Some(span) = scope.into_iter().next()
        {
            obj.insert("span".to_string(), Value::String(span.name().to_string()));
            if let Some(dispatch) = self.dispatch.get().and_then(WeakDispatch::upgrade)
                && let Some(otel_cx) =
                    tracing_opentelemetry::get_otel_context(&span.id(), &dispatch)
            {
                let otel_span = otel_cx.span();
                let span_ctx = otel_span.span_context();
                if span_ctx.is_valid() {
                    obj.insert(
                        "trace_id".to_string(),
                        Value::String(span_ctx.trace_id().to_string()),
                    );
                    obj.insert(
                        "span_id".to_string(),
                        Value::String(span_ctx.span_id().to_string()),
                    );
                }
            }
        }

        let mut visitor = JsonFieldVisitor::new(&mut obj);
        event.record(&mut visitor);

        let serialized = serde_json::to_string(&Value::Object(obj)).map_err(|_| fmt::Error)?;
        writeln!(writer, "{serialized}")
    }
}

struct JsonFieldVisitor<'a> {
    map: &'a mut Map<String, Value>,
}

impl<'a> JsonFieldVisitor<'a> {
    fn new(map: &'a mut Map<String, Value>) -> Self {
        Self { map }
    }

    fn insert_field(&mut self, name: &str, value: Value) {
        // Avoid overwriting reserved top-level envelope keys.
        let key = match name {
            "timestamp" | "level" | "target" | "service" | "span" | "trace_id" | "span_id" => {
                format!("field_{name}")
            }
            other => other.to_string(),
        };
        self.map.insert(key, value);
    }
}

impl Visit for JsonFieldVisitor<'_> {
    fn record_f64(&mut self, field: &tracing::field::Field, value: f64) {
        if let Some(num) = serde_json::Number::from_f64(value) {
            self.insert_field(field.name(), Value::Number(num));
        } else {
            self.insert_field(field.name(), Value::String(value.to_string()));
        }
    }

    fn record_i64(&mut self, field: &tracing::field::Field, value: i64) {
        self.insert_field(field.name(), Value::Number(value.into()));
    }

    fn record_u64(&mut self, field: &tracing::field::Field, value: u64) {
        self.insert_field(field.name(), Value::Number(value.into()));
    }

    fn record_i128(&mut self, field: &tracing::field::Field, value: i128) {
        self.insert_field(field.name(), Value::String(value.to_string()));
    }

    fn record_u128(&mut self, field: &tracing::field::Field, value: u128) {
        self.insert_field(field.name(), Value::String(value.to_string()));
    }

    fn record_bool(&mut self, field: &tracing::field::Field, value: bool) {
        self.insert_field(field.name(), Value::Bool(value));
    }

    fn record_str(&mut self, field: &tracing::field::Field, value: &str) {
        self.insert_field(field.name(), Value::String(value.to_string()));
    }

    fn record_error(
        &mut self,
        field: &tracing::field::Field,
        value: &(dyn std::error::Error + 'static),
    ) {
        self.insert_field(field.name(), Value::String(value.to_string()));
    }

    fn record_debug(&mut self, field: &tracing::field::Field, value: &dyn fmt::Debug) {
        self.insert_field(field.name(), Value::String(format!("{value:?}")));
    }
}

#[cfg(test)]
#[path = "json_format_tests.rs"]
mod tests;
