use super::{
    dto::{
        CopyRoutePayload, CreateRoutePayload, CreateRoutePrintPayload, RouteGeometrySummary,
        RoutePrintEntry, RouteShareDto, RouteSummary, SavedRoute, StudioConfigDto,
        UpdateRouteGeometryPayload, UpdateRoutePayload, UpsertRouteSharePayload,
    },
    error::RouteError,
    service,
};
use crate::{
    auth::AuthUser,
    dem::{DemSourceUsed, error::DemError},
    error::ApiError,
    realtime::{ClientId, RealtimeHub},
    state::AppState,
    storage::PhotoStorage,
};
use std::sync::Arc;
use axum::{
    Json,
    extract::{Path, State},
    http::{HeaderMap, HeaderName, HeaderValue, StatusCode},
    response::IntoResponse,
};
use sqlx::PgPool;
use uuid::Uuid;

pub(super) const X_DEM_SOURCE_HEADER: HeaderName = HeaderName::from_static("x-dem-source");

pub(super) fn dem_source_header(src: DemSourceUsed) -> HeaderValue {
    HeaderValue::from_static(match src {
        DemSourceUsed::Gugik => "gugik",
        DemSourceUsed::Hybrid => "hybrid",
        DemSourceUsed::Terrarium => "terrarium",
    })
}

impl From<RouteError> for ApiError {
    fn from(err: RouteError) -> Self {
        match err {
            RouteError::NotFound(code) => {
                let msg = match code {
                    "route_not_found" => "Route not found",
                    "print_not_found" => "Print entry not found",
                    "elevation_unavailable" => "Nie udało się pobrać profilu wysokościowego dla trasy",
                    "share_target_not_found" => "Nie znaleziono aktywnego użytkownika",
                    "share_not_found" => "Udostępnienie nie istnieje",
                    other => other,
                };
                Self::not_found(code, msg)
            }
            RouteError::Forbidden(code) => {
                let msg = match code {
                    "route_read_only" => "Ta trasa jest udostępniona tylko do podglądu",
                    "route_owner_required" => "Tylko właściciel trasy może wykonać tę operację",
                    "route_delete_owner_required" => "Tylko właściciel trasy może usunąć trasę",
                    other => other,
                };
                Self::forbidden(code, msg)
            }
            RouteError::InvalidInput(msg) => Self::bad_request("invalid_input", msg),
            RouteError::TooManyRequests(msg) => Self::too_many_requests("export_limit", msg, 5),
            RouteError::Dem(dem_err) => match dem_err {
                DemError::InvalidInput(m) => Self::bad_request("invalid_dem_input", m),
                DemError::NotFound(m) => Self::not_found("dem_not_found", m),
                DemError::Upstream { status, message } => {
                    Self::upstream(status, "dem_upstream", message)
                }
                DemError::Http(m) => {
                    tracing::warn!(error = %m, "DEM upstream HTTP error");
                    Self::bad_gateway("dem_unavailable", "Elevation service unavailable")
                }
                DemError::Decode(m) | DemError::Internal(m) => {
                    tracing::error!(error = %m, "DEM processing error");
                    Self::internal()
                }
                DemError::Storage(sql_err) => Self::from_db(sql_err, "dem"),
            },
            RouteError::Place(place_err) => ApiError::from(place_err),
            RouteError::Internal(msg) => {
                tracing::error!(error = %msg, "Route internal error");
                Self::internal()
            }
            RouteError::Storage(sql_err) => Self::from_db(sql_err, "routes"),
        }
    }
}

pub async fn list_routes(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<RouteSummary>>, ApiError> {
    let routes = service::list_routes(&db, user.id).await?;
    Ok(Json(routes))
}

pub async fn list_route_geometries(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<RouteGeometrySummary>>, ApiError> {
    let routes = service::list_route_geometries(&db, user.id).await?;
    Ok(Json(routes))
}

pub async fn get_route(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<Json<SavedRoute>, ApiError> {
    Ok(Json(service::get_route(&db, id, user.id).await?))
}

pub async fn create_route(
    State(state): State<AppState>,
    user: AuthUser,
    client_id: ClientId,
    Json(payload): Json<CreateRoutePayload>,
) -> Result<(StatusCode, Json<RouteSummary>), ApiError> {
    let summary = service::create_route(
        &state.db,
        &state.dem,
        state.realtime.as_ref(),
        &user,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok((StatusCode::CREATED, Json(summary)))
}

pub async fn copy_route(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    payload: Option<Json<CopyRoutePayload>>,
) -> Result<(StatusCode, Json<RouteSummary>), ApiError> {
    let payload = payload.map(|Json(p)| p).unwrap_or_default();
    let summary =
        service::copy_route(&db, realtime.as_ref(), id, &user, payload, client_id.as_deref())
            .await?;
    Ok((StatusCode::CREATED, Json(summary)))
}

pub async fn update_route(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    Json(payload): Json<UpdateRoutePayload>,
) -> Result<Json<RouteSummary>, ApiError> {
    let summary = service::update_route_meta(
        &db,
        realtime.as_ref(),
        id,
        user.id,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(summary))
}

pub async fn list_route_prints(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<Json<Vec<RoutePrintEntry>>, ApiError> {
    let items = service::list_route_prints(&db, id, user.id).await?;
    Ok(Json(items))
}

pub async fn create_route_print(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    Json(payload): Json<CreateRoutePrintPayload>,
) -> Result<(StatusCode, Json<RoutePrintEntry>), ApiError> {
    let entry = service::create_route_print(
        &db,
        realtime.as_ref(),
        id,
        user.id,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok((StatusCode::CREATED, Json(entry)))
}

pub async fn delete_route_print(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path((id, print_id)): Path<(Uuid, Uuid)>,
) -> Result<StatusCode, ApiError> {
    service::delete_route_print(
        &db,
        realtime.as_ref(),
        id,
        print_id,
        user.id,
        client_id.as_deref(),
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn update_route_geometry(
    State(state): State<AppState>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    Json(payload): Json<UpdateRouteGeometryPayload>,
) -> Result<Json<SavedRoute>, ApiError> {
    let saved = service::update_route_geometry(
        &state.db,
        &state.dem,
        state.realtime.as_ref(),
        id,
        user.id,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(saved))
}

pub async fn refresh_route_elevation(
    State(state): State<AppState>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
) -> Result<impl IntoResponse, ApiError> {
    let (saved, dem_source) = service::refresh_route_elevation(
        &state.db,
        &state.dem,
        state.realtime.as_ref(),
        id,
        user.id,
        client_id.as_deref(),
    )
    .await?;
    let mut headers = HeaderMap::new();
    headers.insert(X_DEM_SOURCE_HEADER, dem_source_header(dem_source));
    Ok((headers, Json(saved)))
}

pub async fn save_studio_config(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Json(config): Json<StudioConfigDto>,
) -> Result<StatusCode, ApiError> {
    service::save_studio_config(&db, id, user.id, config).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_route(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
) -> Result<StatusCode, ApiError> {
    service::delete_route(
        &db,
        photo_storage.as_ref(),
        realtime.as_ref(),
        id,
        user.id,
        client_id.as_deref(),
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn list_route_shares(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(id): Path<Uuid>,
) -> Result<Json<Vec<RouteShareDto>>, ApiError> {
    let shares = service::list_route_shares(&db, id, user.id).await?;
    Ok(Json(shares))
}

pub async fn upsert_route_share(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    Json(payload): Json<UpsertRouteSharePayload>,
) -> Result<Json<RouteShareDto>, ApiError> {
    let share = service::upsert_route_share(
        &db,
        realtime.as_ref(),
        id,
        user.id,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(share))
}

pub async fn delete_route_share(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path((id, target_user_id)): Path<(Uuid, Uuid)>,
) -> Result<StatusCode, ApiError> {
    service::delete_route_share(
        &db,
        realtime.as_ref(),
        id,
        user.id,
        target_user_id,
        client_id.as_deref(),
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn leave_shared_route(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
) -> Result<StatusCode, ApiError> {
    service::leave_shared_route(&db, realtime.as_ref(), id, user.id, client_id.as_deref()).await?;
    Ok(StatusCode::NO_CONTENT)
}
