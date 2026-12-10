use super::model::{MapSettingsPatch, PeerUser, Role, UserProfile};
use serde::{Deserialize, Serialize};

pub use super::model::UserMapSettings as UserMapSettingsDto;

#[derive(Debug, Default, Clone, Deserialize)]
pub struct PatchUserMapSettingsDto {
    pub basemap: Option<String>,
    pub is_3d: Option<bool>,
    pub exaggeration: Option<f64>,
    pub planning_route_color: Option<String>,
    pub display_route_color: Option<String>,
}

impl From<PatchUserMapSettingsDto> for MapSettingsPatch {
    fn from(dto: PatchUserMapSettingsDto) -> Self {
        Self {
            basemap: dto.basemap,
            is_3d: dto.is_3d,
            exaggeration: dto.exaggeration,
            planning_route_color: dto.planning_route_color,
            display_route_color: dto.display_route_color,
        }
    }
}

#[derive(Debug, Default, Deserialize)]
pub struct LoginParams {
    pub next: Option<String>,
    pub iss: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct MobileLoginQuery {
    pub code_challenge: String,
    pub redirect_uri: String,
    pub iss: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct MobileExchangeRequestDto {
    pub code: String,
    pub code_verifier: String,
    #[serde(default)]
    pub device_name: Option<String>,
}

#[derive(Debug, Serialize)]
pub struct MobileSessionResponseDto {
    pub session_token: String,
    pub expires_at: String,
    pub user: UserProfileDto,
}

#[derive(Deserialize)]
pub struct CallbackQuery {
    pub code: Option<String>,
    pub state: Option<String>,
    pub error: Option<String>,
}

#[derive(Deserialize)]
pub struct BackchannelLogoutForm {
    pub logout_token: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum UserRoleDto {
    Admin,
    User,
}

impl From<Role> for UserRoleDto {
    fn from(role: Role) -> Self {
        match role {
            Role::Admin => Self::Admin,
            Role::User => Self::User,
        }
    }
}

#[derive(Debug, Clone, Serialize)]
pub struct UserProfileDto {
    pub id: String,
    pub username: String,
    pub display_name: String,
    pub role: UserRoleDto,
    pub map_settings: UserMapSettingsDto,
}

impl From<UserProfile> for UserProfileDto {
    fn from(p: UserProfile) -> Self {
        Self {
            id: p.user.id.to_string(),
            username: p.user.username,
            display_name: p.user.display_name,
            role: UserRoleDto::from(p.user.role),
            map_settings: p.map_settings,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct AuthStatusDto {
    pub authenticated: bool,
    pub user: Option<UserProfileDto>,
}

#[derive(Debug, Serialize)]
pub struct LogoutResponseDto {
    pub ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub end_session_url: Option<String>,
}

#[derive(Debug, Serialize)]
pub struct PeerUserDto {
    pub id: String,
    pub username: String,
    pub display_name: String,
}

impl From<PeerUser> for PeerUserDto {
    fn from(p: PeerUser) -> Self {
        Self {
            id: p.id.to_string(),
            username: p.username,
            display_name: p.display_name,
        }
    }
}

#[cfg(test)]
#[path = "dto_tests.rs"]
mod tests;
