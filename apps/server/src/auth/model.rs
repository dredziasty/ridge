use serde::{Deserialize, Serialize};
use std::future::Future;
use std::pin::Pin;
use std::sync::Arc;
use uuid::Uuid;

pub type OnAdminLoginHook =
    Arc<dyn Fn(Uuid, String) -> Pin<Box<dyn Future<Output = ()> + Send>> + Send + Sync>;

#[derive(Debug, Clone, Copy)]
pub enum AuthLifecycleEvent {
    UserLoggedIn,
    UserLoggedOut,
    BackchannelLogout { user_id: Uuid },
}

pub type AuthLifecycleHook = Arc<dyn Fn(AuthLifecycleEvent) + Send + Sync>;

fn default_true() -> bool {
    true
}

fn default_exaggeration() -> f64 {
    1.3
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
}

impl Default for UserMapSettings {
    fn default() -> Self {
        Self {
            basemap: None,
            is_3d: true,
            exaggeration: default_exaggeration(),
            layers: MapLayersSettings::default(),
        }
    }
}

impl UserMapSettings {
    pub fn from_json_value(value: serde_json::Value) -> Self {
        serde_json::from_value::<Self>(value)
            .unwrap_or_default()
            .sanitized()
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
