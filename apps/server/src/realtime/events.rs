use serde::Serialize;
use uuid::Uuid;

pub const CLIENT_ID_HEADER: &str = "x-ridge-client-id";

pub const EVENT_PHOTO_STORAGE_CHANGED: &str = "photo_storage_changed";
pub const EVENT_ADMIN_USERS_CHANGED: &str = "admin_users_changed";
pub const EVENT_TILE_CACHE_CHANGED: &str = "tile_cache_changed";
pub const EVENT_DB_STATS_CHANGED: &str = "db_stats_changed";
pub const EVENT_MAP_CONFIG_CHANGED: &str = "map_config_changed";
pub const EVENT_USER_MAP_SETTINGS_CHANGED: &str = "user_map_settings_changed";
pub const EVENT_RECENT_PLACES_CHANGED: &str = "recent_places_changed";
pub const EVENT_MOBILE_RELEASES_CHANGED: &str = "mobile_releases_changed";

const MAX_CLIENT_ID_LEN: usize = 64;

pub fn sanitize_client_id(raw: &str) -> Option<String> {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.len() > MAX_CLIENT_ID_LEN {
        return None;
    }
    if !trimmed
        .bytes()
        .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
    {
        return None;
    }
    Some(trimmed.to_string())
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum RouteChangeKind {
    Created,
    Meta,
    StatsExclusion,
    Geometry,
    Elevation,
    Prints,
    Shares,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum RouteRemovedReason {
    Deleted,
    Unshared,
    Left,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum SessionRevokedReason {
    Revoked,
    AccountDisabled,
    BackchannelLogout,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum PresetScope {
    User,
    System,
}

#[derive(Debug, Serialize)]
pub struct RouteChangedEvent {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub kind: RouteChangeKind,
    pub actor_user_id: String,
}

impl RouteChangedEvent {
    pub fn new(route_id: Uuid, kind: RouteChangeKind, actor_user_id: Uuid) -> Self {
        Self {
            event_type: "route_changed",
            route_id: route_id.to_string(),
            kind,
            actor_user_id: actor_user_id.to_string(),
        }
    }
}

#[derive(Debug, Serialize)]
pub struct RouteRemovedEvent {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub reason: RouteRemovedReason,
    pub actor_user_id: String,
}

impl RouteRemovedEvent {
    pub fn new(route_id: Uuid, reason: RouteRemovedReason, actor_user_id: Uuid) -> Self {
        Self {
            event_type: "route_removed",
            route_id: route_id.to_string(),
            reason,
            actor_user_id: actor_user_id.to_string(),
        }
    }
}

#[derive(Debug, Serialize)]
pub struct SessionRevokedEvent {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub reason: SessionRevokedReason,
}

impl SessionRevokedEvent {
    pub fn new(reason: SessionRevokedReason) -> Self {
        Self {
            event_type: "session_revoked",
            reason,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PresetsChangedEvent {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub scope: PresetScope,
    pub preset_id: String,
}

impl PresetsChangedEvent {
    pub fn new(scope: PresetScope, preset_id: Uuid) -> Self {
        Self {
            event_type: "presets_changed",
            scope,
            preset_id: preset_id.to_string(),
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PhotoDeletedEvent {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub photo_id: String,
}

impl PhotoDeletedEvent {
    pub fn new(route_id: Uuid, photo_id: Uuid) -> Self {
        Self {
            event_type: "photo_deleted",
            route_id: route_id.to_string(),
            photo_id: photo_id.to_string(),
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PhotosMatchedEvent {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub matched_count: usize,
}

impl PhotosMatchedEvent {
    pub fn new(route_id: Uuid, matched_count: usize) -> Self {
        Self {
            event_type: "photos_matched",
            route_id: route_id.to_string(),
            matched_count,
        }
    }
}
