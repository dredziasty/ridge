use super::{
    dto::{AdminUserDto, DbStatsDto, PhotoStorageStatsDto, UpdateAdminUserPayload},
    error::AdminError,
    service,
};
use crate::{
    auth::AuthUser,
    error::ApiError,
    photos::PhotoConfig,
    realtime::{ClientId, RealtimeHub},
    storage::PhotoStorage,
};
use axum::{
    Extension, Json,
    extract::{Path, State},
    http::StatusCode,
};
use sqlx::PgPool;
use std::sync::Arc;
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
            AdminError::PhotoStorage(storage_err) => {
                tracing::error!(error = %storage_err, "Photo disk storage stats error");
                Self::internal()
            }
            AdminError::Photos(photo_err) => {
                tracing::error!(error = %photo_err, "Photo stats query error");
                Self::internal()
            }
            AdminError::Storage(sql_err) => Self::from_db(sql_err, "admin"),
        }
    }
}

pub async fn get_db_stats(State(db): State<PgPool>) -> Result<Json<DbStatsDto>, ApiError> {
    Ok(Json(service::get_db_stats(&db).await?))
}

pub async fn get_photo_stats(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    Extension(photo_config): Extension<Arc<PhotoConfig>>,
) -> Result<Json<PhotoStorageStatsDto>, ApiError> {
    Ok(Json(
        service::get_photo_stats(&db, photo_storage.as_ref(), photo_config.as_ref()).await?,
    ))
}

pub async fn list_users(State(db): State<PgPool>) -> Result<Json<Vec<AdminUserDto>>, ApiError> {
    Ok(Json(service::list_users(&db).await?))
}

pub async fn update_user_active(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    admin: AuthUser,
    client_id: ClientId,
    Path(target_id): Path<Uuid>,
    Json(payload): Json<UpdateAdminUserPayload>,
) -> Result<StatusCode, ApiError> {
    service::update_user_active(
        &db,
        realtime.as_ref(),
        admin.id,
        target_id,
        payload.is_active,
        client_id.as_deref(),
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn revoke_user_sessions(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    client_id: ClientId,
    Path(target_id): Path<Uuid>,
) -> Result<StatusCode, ApiError> {
    service::revoke_user_sessions(&db, realtime.as_ref(), target_id, client_id.as_deref()).await?;
    Ok(StatusCode::NO_CONTENT)
}
