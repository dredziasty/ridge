use super::{
    dto::{CreatePresetPayload, StudioPresetDto, ToleranceTestOptionsDto, UpdatePresetPayload},
    error::PresetError,
    service,
};
use crate::{
    auth::AuthUser,
    error::ApiError,
    realtime::{ClientId, RealtimeHub},
    routes::ExportConcurrencyLimiter,
};
use axum::{
    Extension, Json,
    extract::{Path, State},
    http::{HeaderMap, HeaderValue, StatusCode, header},
    response::IntoResponse,
};
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

impl From<PresetError> for ApiError {
    fn from(err: PresetError) -> Self {
        match err {
            PresetError::NotFound => Self::not_found("preset_not_found", "Nie znaleziono presetu"),
            PresetError::Forbidden(code) => {
                let msg = match code {
                    "system_preset_create_forbidden" => {
                        "Tylko administrator może tworzyć presety systemowe"
                    }
                    "system_preset_read_only" => {
                        "Presety systemowe są tylko do odczytu — zapisz kopię jako własny preset"
                    }
                    "system_preset_delete_forbidden" => "Nie można usunąć presetu systemowego",
                    other => other,
                };
                Self::forbidden(code, msg)
            }
            PresetError::InvalidInput(code) => {
                let msg = match code.as_str() {
                    "invalid_preset_name" => "Nazwa presetu musi mieć od 1 do 64 znaków".to_string(),
                    "invalid_preset_config" => "config musi być obiektem JSON".to_string(),
                    "invalid_preset_description" => {
                        "Opis presetu może mieć maksymalnie 160 znaków".to_string()
                    }
                    _ => code,
                };
                Self::bad_request("invalid_input", msg)
            }
            PresetError::TooManyRequests(msg) => Self::too_many_requests("export_limit", msg, 5),
            PresetError::Internal(msg) => {
                tracing::error!(error = %msg, "Preset internal error");
                Self::internal()
            }
            PresetError::Storage(sql_err) => Self::from_db(sql_err, "presets"),
        }
    }
}

pub async fn list_presets(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<StudioPresetDto>>, ApiError> {
    Ok(Json(service::list_presets(&db, &user).await?))
}

pub async fn create_preset(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Json(payload): Json<CreatePresetPayload>,
) -> Result<(StatusCode, Json<StudioPresetDto>), ApiError> {
    let created =
        service::create_preset(&db, realtime.as_ref(), &user, payload, client_id.as_deref())
            .await?;
    Ok((StatusCode::CREATED, Json(created)))
}

pub async fn update_preset(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    Json(payload): Json<UpdatePresetPayload>,
) -> Result<Json<StudioPresetDto>, ApiError> {
    let updated =
        service::update_preset(&db, realtime.as_ref(), id, &user, payload, client_id.as_deref())
            .await?;
    Ok(Json(updated))
}

pub async fn delete_preset(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
) -> Result<StatusCode, ApiError> {
    service::delete_preset(&db, realtime.as_ref(), id, &user, client_id.as_deref()).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn export_tolerance_test(
    Extension(export_limiter): Extension<Arc<ExportConcurrencyLimiter>>,
    user: AuthUser,
    payload: Option<Json<ToleranceTestOptionsDto>>,
) -> Result<impl IntoResponse, ApiError> {
    let options = payload.map(|Json(opts)| opts).unwrap_or_default();
    let exported = service::export_tolerance_test(&export_limiter, &user, options).await?;

    let mut headers = HeaderMap::new();
    headers.insert(header::CONTENT_TYPE, HeaderValue::from_static("model/stl"));
    if let Ok(disposition) =
        HeaderValue::from_str(&format!("attachment; filename=\"{}\"", exported.filename))
    {
        headers.insert(header::CONTENT_DISPOSITION, disposition);
    }

    Ok((headers, exported.bytes))
}
