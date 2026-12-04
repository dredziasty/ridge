use super::{
    dto::{AdminUserDto, DbStatsDto, UpdateAdminUserPayload},
    error::AdminError,
    service,
};
use crate::{auth::AuthUser, error::ApiError};
use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use sqlx::PgPool;
use uuid::Uuid;

impl From<AdminError> for ApiError {
    fn from(err: AdminError) -> Self {
        match err {
            AdminError::SelfDeactivation => Self::bad_request(
                "self_deactivation",
                "Nie możesz zablokować własnego konta administratora",
            ),
            AdminError::UserNotFound => {
                Self::not_found("user_not_found", "Nie znaleziono użytkownika")
            }
            AdminError::Auth(auth_err) => ApiError::from(auth_err),
            AdminError::Storage(sql_err) => Self::from_db(sql_err, "admin"),
        }
    }
}

pub async fn get_db_stats(State(db): State<PgPool>) -> Result<Json<DbStatsDto>, ApiError> {
    Ok(Json(service::get_db_stats(&db).await?))
}

pub async fn list_users(State(db): State<PgPool>) -> Result<Json<Vec<AdminUserDto>>, ApiError> {
    Ok(Json(service::list_users(&db).await?))
}

pub async fn update_user_active(
    State(db): State<PgPool>,
    admin: AuthUser,
    Path(target_id): Path<Uuid>,
    Json(payload): Json<UpdateAdminUserPayload>,
) -> Result<StatusCode, ApiError> {
    service::update_user_active(&db, admin.id, target_id, payload.is_active).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn revoke_user_sessions(
    State(db): State<PgPool>,
    Path(target_id): Path<Uuid>,
) -> Result<StatusCode, ApiError> {
    service::revoke_user_sessions(&db, target_id).await?;
    Ok(StatusCode::NO_CONTENT)
}
