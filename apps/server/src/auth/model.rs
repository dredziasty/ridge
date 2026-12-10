use serde::{Deserialize, Serialize};
use std::future::Future;
use std::pin::Pin;
use std::sync::Arc;
use uuid::Uuid;

pub type OnAdminLoginHook =
    Arc<dyn Fn(Uuid, String) -> Pin<Box<dyn Future<Output = ()> + Send>> + Send + Sync>;

#[derive(Debug, Clone)]
pub enum AuthLifecycleEvent {
    UserLoggedIn,
    UserLoggedOut,
    BackchannelLogout {
        user_id: Uuid,
    },
    MapSettingsChanged {
        user_id: Uuid,
        origin_client_id: Option<String>,
    },
}

pub type AuthLifecycleHook = Arc<dyn Fn(AuthLifecycleEvent) + Send + Sync>;

pub const DEFAULT_PLANNING_ROUTE_COLOR: &str = "#ec4899";
pub const DEFAULT_DISPLAY_ROUTE_COLOR: &str = "#f97316";

fn default_true() -> bool {
    true
}

fn default_exaggeration() -> f64 {
    1.3
}

fn default_planning_route_color() -> String {
    DEFAULT_PLANNING_ROUTE_COLOR.to_string()
}

fn default_display_route_color() -> String {
    DEFAULT_DISPLAY_ROUTE_COLOR.to_string()
}

fn sanitize_hex_color(raw: &str, fallback: &'static str) -> String {
    let trimmed = raw.trim();
    if trimmed.len() == 7
        && trimmed.starts_with('#')
        && trimmed.bytes().skip(1).all(|b| b.is_ascii_hexdigit())
    {
        trimmed.to_ascii_lowercase()
    } else {
        fallback.to_string()
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Role {
    Admin,
    User,
}

impl Role {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Admin => "admin",
            Self::User => "user",
        }
    }

    pub fn from_db(raw: &str) -> Self {
        match raw {
            "admin" => Self::Admin,
            _ => Self::User,
        }
    }

    pub fn is_admin(self) -> bool {
        self == Self::Admin
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MapLayersSettings {
    #[serde(default = "default_true")]
    pub trails_vector: bool,
    #[serde(default)]
    pub trails_hiking: bool,
    #[serde(default = "default_true")]
    pub hillshade: bool,
    #[serde(default = "default_true")]
    pub route: bool,
    #[serde(default = "default_true")]
    pub photos: bool,
    #[serde(default)]
    pub show_all_routes: bool,
}

impl Default for MapLayersSettings {
    fn default() -> Self {
        Self {
            trails_vector: true,
            trails_hiking: false,
            hillshade: true,
            route: true,
            photos: true,
            show_all_routes: false,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct UserMapSettings {
    #[serde(default)]
    pub basemap: Option<String>,
    #[serde(default = "default_true")]
    pub is_3d: bool,
    #[serde(default = "default_exaggeration")]
    pub exaggeration: f64,
    #[serde(default)]
    pub layers: MapLayersSettings,
    #[serde(default = "default_planning_route_color")]
    pub planning_route_color: String,
    #[serde(default = "default_display_route_color")]
    pub display_route_color: String,
}

#[derive(Debug, Default, Clone)]
pub struct MapSettingsPatch {
    pub basemap: Option<String>,
    pub is_3d: Option<bool>,
    pub exaggeration: Option<f64>,
    pub planning_route_color: Option<String>,
    pub display_route_color: Option<String>,
}

impl Default for UserMapSettings {
    fn default() -> Self {
        Self {
            basemap: None,
            is_3d: true,
            exaggeration: default_exaggeration(),
            layers: MapLayersSettings::default(),
            planning_route_color: default_planning_route_color(),
            display_route_color: default_display_route_color(),
        }
    }
}

impl UserMapSettings {
    pub fn from_json_value(value: serde_json::Value) -> Self {
        serde_json::from_value::<Self>(value)
            .unwrap_or_default()
            .sanitized()
    }

    pub fn apply_patch(mut self, patch: MapSettingsPatch) -> Self {
        if let Some(basemap) = patch.basemap {
            self.basemap = Some(basemap);
        }
        if let Some(is_3d) = patch.is_3d {
            self.is_3d = is_3d;
        }
        if let Some(exaggeration) = patch.exaggeration {
            self.exaggeration = exaggeration;
        }
        if let Some(planning_route_color) = patch.planning_route_color {
            self.planning_route_color = planning_route_color;
        }
        if let Some(display_route_color) = patch.display_route_color {
            self.display_route_color = display_route_color;
        }
        self.sanitized()
    }

    pub fn sanitized(mut self) -> Self {
        self.basemap = self
            .basemap
            .map(|raw| raw.trim().chars().take(64).collect::<String>())
            .filter(|s| !s.is_empty());

        self.exaggeration = if self.exaggeration.is_finite() {
            (self.exaggeration.clamp(0.0, 3.0) * 10.0).round() / 10.0
        } else {
            default_exaggeration()
        };

        self.planning_route_color =
            sanitize_hex_color(&self.planning_route_color, DEFAULT_PLANNING_ROUTE_COLOR);
        self.display_route_color =
            sanitize_hex_color(&self.display_route_color, DEFAULT_DISPLAY_ROUTE_COLOR);

        self
    }
}

#[derive(Debug, Clone)]
pub struct CurrentUser {
    pub id: Uuid,
    pub username: String,
    pub display_name: String,
    pub role: Role,
}

#[derive(Debug, Clone)]
pub struct UserProfile {
    pub user: CurrentUser,
    pub map_settings: UserMapSettings,
}

#[derive(Debug, Clone)]
pub struct PeerUser {
    pub id: Uuid,
    pub username: String,
    pub display_name: String,
}
