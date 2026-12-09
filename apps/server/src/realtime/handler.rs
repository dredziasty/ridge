use super::{
    events::{CLIENT_ID_HEADER, sanitize_client_id},
    hub::RealtimeHub,
};
use crate::{
    auth::{AuthState, AuthUser, config::extract_origin},
    error::ApiError,
    telemetry::metrics::WsConnectionGuard,
};
use axum::{
    extract::{
        FromRequestParts, Query, State,
        ws::{Message, WebSocket, WebSocketUpgrade},
    },
    http::{HeaderMap, header, request::Parts},
    response::Response,
};
use bytes::Bytes;
use serde::Deserialize;
use std::convert::Infallible;
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::broadcast::error::RecvError;
use tracing::debug;
use uuid::Uuid;

const KEEPALIVE_PING_INTERVAL: Duration = Duration::from_secs(25);
const RESYNC_FRAME: &str = r#"{"type":"resync"}"#;
const PONG_FRAME: &str = r#"{"type":"pong"}"#;

#[derive(Debug, Clone, Default)]
pub struct ClientId(pub Option<String>);

impl ClientId {
    pub fn as_deref(&self) -> Option<&str> {
        self.0.as_deref()
    }
}

impl<S> FromRequestParts<S> for ClientId
where
    S: Send + Sync,
{
    type Rejection = Infallible;

    async fn from_request_parts(parts: &mut Parts, _state: &S) -> Result<Self, Self::Rejection> {
        let value = parts
            .headers
            .get(CLIENT_ID_HEADER)
            .and_then(|v| v.to_str().ok())
            .and_then(sanitize_client_id);
        Ok(Self(value))
    }
}

#[derive(Debug, Default, Deserialize)]
pub struct WsConnectQuery {
    pub client_id: Option<String>,
}

#[derive(Deserialize)]
struct IncomingClientMessage {
    #[serde(rename = "type")]
    kind: String,
}

pub async fn ws_upgrade(
    ws: WebSocketUpgrade,
    user: AuthUser,
    State(hub): State<Arc<RealtimeHub>>,
    State(auth): State<AuthState>,
    Query(query): Query<WsConnectQuery>,
    headers: HeaderMap,
) -> Result<Response, ApiError> {
    verify_ws_origin(&headers, &auth)?;
    let user_id = user.id;
    let is_admin = user.role.is_admin();
    let client_id = query
        .client_id
        .as_deref()
        .and_then(sanitize_client_id)
        .or_else(|| {
            headers
                .get(CLIENT_ID_HEADER)
                .and_then(|v| v.to_str().ok())
                .and_then(sanitize_client_id)
        });
    Ok(ws.on_upgrade(move |socket| handle_socket(socket, hub, user_id, is_admin, client_id)))
}

fn verify_ws_origin(headers: &HeaderMap, auth: &AuthState) -> Result<(), ApiError> {
    if let Some(fetch_site) = headers
        .get("sec-fetch-site")
        .and_then(|v| v.to_str().ok())
        && !fetch_site.eq_ignore_ascii_case("same-origin")
    {
        return Err(ApiError::forbidden(
            "ws_cross_origin",
            "Cross-origin WebSocket connection blocked",
        ));
    }

    if let Some(expected_origin) = auth.config.app_origin.as_deref()
        && let Some(origin_raw) = headers.get(header::ORIGIN).and_then(|v| v.to_str().ok())
    {
        let valid = extract_origin(origin_raw).is_some_and(|origin| origin == expected_origin);
        if !valid {
            return Err(ApiError::forbidden(
                "ws_invalid_origin",
                "Invalid WebSocket Origin header",
            ));
        }
    }

    Ok(())
}

async fn handle_socket(
    mut socket: WebSocket,
    hub: Arc<RealtimeHub>,
    user_id: Uuid,
    is_admin: bool,
    client_id: Option<String>,
) {
    let _ws_guard = WsConnectionGuard::enter();
    let mut rx = hub.subscribe();
    let mut ping_interval = tokio::time::interval(KEEPALIVE_PING_INTERVAL);
    // Skip immediate initial tick.
    ping_interval.tick().await;

    debug!(%user_id, is_admin, ?client_id, "WebSocket client connected");

    loop {
        tokio::select! {
            recv = rx.recv() => {
                match recv {
                    Ok(frame) => {
                        if !frame.should_deliver(user_id, is_admin, client_id.as_deref()) {
                            continue;
                        }
                        if socket.send(Message::Text(frame.json.as_ref().into())).await.is_err() {
                            break;
                        }
                        if frame.disconnect_after {
                            let _ = socket.send(Message::Close(None)).await;
                            break;
                        }
                    }
                    Err(RecvError::Lagged(skipped)) => {
                        debug!(%user_id, skipped, "WebSocket client lagged; sending resync");
                        if socket.send(Message::Text(RESYNC_FRAME.into())).await.is_err() {
                            break;
                        }
                    }
                    Err(RecvError::Closed) => break,
                }
            }
            _ = ping_interval.tick() => {
                if socket.send(Message::Ping(Bytes::new())).await.is_err() {
                    break;
                }
            }
            incoming = socket.recv() => {
                match incoming {
                    Some(Ok(Message::Close(_))) | None => break,
                    Some(Ok(Message::Text(text))) => {
                        if let Ok(msg) = serde_json::from_str::<IncomingClientMessage>(text.as_str())
                            && msg.kind == "ping"
                            && socket.send(Message::Text(PONG_FRAME.into())).await.is_err()
                        {
                            break;
                        }
                    }
                    Some(Ok(_)) => {}
                    Some(Err(_)) => break,
                }
            }
        }
    }

    debug!(%user_id, "WebSocket client disconnected");
}

#[cfg(test)]
#[path = "handler_tests.rs"]
mod tests;
