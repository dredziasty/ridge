pub mod events;
mod handler;
pub mod hub;

pub use events::{
    EVENT_ADMIN_USERS_CHANGED, EVENT_DB_STATS_CHANGED, EVENT_MAP_CONFIG_CHANGED,
    EVENT_MOBILE_RELEASES_CHANGED, EVENT_PHOTO_STORAGE_CHANGED, EVENT_RECENT_PLACES_CHANGED,
    EVENT_TILE_CACHE_CHANGED, EVENT_USER_MAP_SETTINGS_CHANGED, PhotoDeletedEvent,
    PhotosMatchedEvent, PresetScope, PresetsChangedEvent, RouteChangeKind, RouteChangedEvent,
    RouteRemovedEvent, RouteRemovedReason, SessionRevokedReason,
};
pub use handler::ClientId;
pub use hub::{EventAudience, RealtimeHub};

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
