mod handler;
pub mod hub;

pub use hub::{EVENT_PHOTO_STORAGE_CHANGED, EventAudience, RealtimeHub};

use crate::auth::AuthState;
use axum::{Router, extract::FromRef, routing::get};
use std::sync::Arc;

pub fn router<S>() -> Router<S>
where
    S: Clone + Send + Sync + 'static,
    Arc<RealtimeHub>: FromRef<S>,
    AuthState: FromRef<S>,
{
    Router::new().route("/ws", get(handler::ws_upgrade))
}
