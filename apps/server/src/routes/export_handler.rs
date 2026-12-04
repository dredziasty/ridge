use super::{
    export_dto::{
        DemQuery, DemSourceQuery, Export3mfPayload, ExportBundlePayload, InlayOptionsDto,
        RoutePlacesQuery, RoutePlacesResponse,
    },
    export_limit::ExportConcurrencyLimiter,
    handler::{X_DEM_SOURCE_HEADER, dem_source_header},
    service,
    stl::InlayPart,
};
use crate::{auth::AuthUser, dem::DemSourceMode, error::ApiError, state::AppState};
use axum::{
    Extension, Json,
    extract::{Path, Query, State},
    http::{HeaderMap, HeaderValue, header},
    response::IntoResponse,
};
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

pub async fn export_route_dem(
    State(state): State<AppState>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Query(query): Query<DemQuery>,
) -> Result<impl IntoResponse, ApiError> {
    let (bytes, dem_source) =
        service::export_route_dem(&state.db, &state.dem, id, user.id, query).await?;
    let mut headers = HeaderMap::new();
    headers.insert(
        header::CONTENT_TYPE,
        HeaderValue::from_static("application/octet-stream"),
    );
    headers.insert(X_DEM_SOURCE_HEADER, dem_source_header(dem_source));
    Ok((headers, bytes))
}

pub async fn get_route_places(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Query(query): Query<RoutePlacesQuery>,
) -> Result<Json<RoutePlacesResponse>, ApiError> {
    let resp = service::find_route_places(&db, id, user.id, query).await?;
    Ok(Json(resp))
}

pub async fn export_route_3mf(
    State(state): State<AppState>,
    Extension(export_limiter): Extension<Arc<ExportConcurrencyLimiter>>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Query(dem_query): Query<DemSourceQuery>,
    payload: Option<Json<Export3mfPayload>>,
) -> Result<impl IntoResponse, ApiError> {
    let payload = payload.map(|Json(p)| p).unwrap_or_default();
    let exported = service::export_route_3mf(
        &state.db,
        &state.dem,
        &export_limiter,
        &user,
        id,
        dem_query.dem_source.map(DemSourceMode::from),
        payload,
    )
    .await?;

    Ok((attachment_headers("model/3mf", &exported.filename), exported.bytes))
}

pub async fn export_route_inlay_base(
    State(state): State<AppState>,
    Extension(export_limiter): Extension<Arc<ExportConcurrencyLimiter>>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Query(dem_query): Query<DemSourceQuery>,
    payload: Option<Json<InlayOptionsDto>>,
) -> Result<impl IntoResponse, ApiError> {
    let options = payload.map(|Json(opts)| opts).unwrap_or_default();
    let exported = service::export_route_inlay_part(
        &state.db,
        &state.dem,
        &export_limiter,
        &user,
        id,
        InlayPart::Base,
        dem_query.dem_source.map(DemSourceMode::from),
        options,
    )
    .await?;

    Ok((attachment_headers("model/stl", &exported.filename), exported.bytes))
}

pub async fn export_route_inlay_insert(
    State(state): State<AppState>,
    Extension(export_limiter): Extension<Arc<ExportConcurrencyLimiter>>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Query(dem_query): Query<DemSourceQuery>,
    payload: Option<Json<InlayOptionsDto>>,
) -> Result<impl IntoResponse, ApiError> {
    let options = payload.map(|Json(opts)| opts).unwrap_or_default();
    let exported = service::export_route_inlay_part(
        &state.db,
        &state.dem,
        &export_limiter,
        &user,
        id,
        InlayPart::Insert,
        dem_query.dem_source.map(DemSourceMode::from),
        options,
    )
    .await?;

    Ok((attachment_headers("model/stl", &exported.filename), exported.bytes))
}

pub async fn export_route_bundle(
    State(state): State<AppState>,
    Extension(export_limiter): Extension<Arc<ExportConcurrencyLimiter>>,
    user: AuthUser,
    Path(id): Path<Uuid>,
    Query(dem_query): Query<DemSourceQuery>,
    payload: Option<Json<ExportBundlePayload>>,
) -> Result<impl IntoResponse, ApiError> {
    let payload = payload.map(|Json(p)| p).unwrap_or_default();
    let exported = service::export_route_bundle(
        &state.db,
        &state.dem,
        &export_limiter,
        &user,
        id,
        dem_query.dem_source.map(DemSourceMode::from),
        payload,
    )
    .await?;

    Ok((
        attachment_headers("application/zip", &exported.filename),
        exported.bytes,
    ))
}

fn attachment_headers(content_type: &'static str, filename: &str) -> HeaderMap {
    let mut headers = HeaderMap::new();
    headers.insert(header::CONTENT_TYPE, HeaderValue::from_static(content_type));
    if let Ok(disposition) = HeaderValue::from_str(&format!("attachment; filename=\"{filename}\"")) {
        headers.insert(header::CONTENT_DISPOSITION, disposition);
    }
    headers
}
