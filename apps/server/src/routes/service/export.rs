use super::crud::get_route;
use crate::{
    auth::CurrentUser,
    dem::{DemService, DemSourceMode, DemSourceUsed},
    routes::{
        error::RouteError,
        export_dto::{
            DemQuery, Export3mfPayload, ExportBundlePayload, InlayOptionsDto, RoutePlacesQuery,
            RoutePlacesResponse,
        },
        export_limit::ExportConcurrencyLimiter,
        stl::{self, Exported3mf, ExportedBundle, ExportedInlayPart, InlayPart},
    },
};
use ridge_stl::{ColorOptions, InlayOptions, MaterialPalette};
use sqlx::PgPool;
use uuid::Uuid;

pub async fn export_route_dem(
    db: &PgPool,
    dem: &DemService,
    id: Uuid,
    user_id: Uuid,
    query: DemQuery,
) -> Result<(Vec<u8>, DemSourceUsed), RouteError> {
    let route = get_route(db, id, user_id).await?;
    stl::export_route_dem(
        db,
        dem,
        id,
        &route.name,
        &route.route_coords,
        query.margin_pct,
        query.rotation_deg,
        query.offset_x_pct,
        query.offset_y_pct,
        query.square_crop,
        query.max_grid,
        query.dem_source.map(DemSourceMode::from),
    )
    .await
}

pub async fn find_route_places(
    db: &PgPool,
    id: Uuid,
    user_id: Uuid,
    query: RoutePlacesQuery,
) -> Result<RoutePlacesResponse, RouteError> {
    let route = get_route(db, id, user_id).await?;
    stl::find_route_places(
        db,
        &route.route_coords,
        query.margin_pct,
        query.rotation_deg,
        query.offset_x_pct,
        query.offset_y_pct,
        query.square_crop,
        query.limit,
    )
    .await
}

pub async fn export_route_3mf(
    db: &PgPool,
    dem: &DemService,
    limiter: &ExportConcurrencyLimiter,
    user: &CurrentUser,
    id: Uuid,
    dem_source: Option<DemSourceMode>,
    payload: Export3mfPayload,
) -> Result<Exported3mf, RouteError> {
    let _permit = limiter.try_acquire(user.id, user.role.is_admin())?;
    let options = InlayOptions::try_from(payload.options)?;
    let colors = ColorOptions::try_from(payload.colors)?;
    let palette = MaterialPalette::from(payload.palette);
    let route = get_route(db, id, user.id).await?;
    stl::export_route_3mf(
        db,
        dem,
        id,
        &route.name,
        &route.route_coords,
        options,
        colors,
        palette,
        dem_source,
    )
    .await
}

#[allow(clippy::too_many_arguments)]
pub async fn export_route_inlay_part(
    db: &PgPool,
    dem: &DemService,
    limiter: &ExportConcurrencyLimiter,
    user: &CurrentUser,
    id: Uuid,
    part: InlayPart,
    dem_source: Option<DemSourceMode>,
    options_dto: InlayOptionsDto,
) -> Result<ExportedInlayPart, RouteError> {
    let _permit = limiter.try_acquire(user.id, user.role.is_admin())?;
    let options = InlayOptions::try_from(options_dto)?;
    let route = get_route(db, id, user.id).await?;
    stl::export_route_inlay_part(
        db,
        dem,
        id,
        &route.name,
        &route.route_coords,
        part,
        options,
        dem_source,
    )
    .await
}

pub async fn export_route_bundle(
    db: &PgPool,
    dem: &DemService,
    limiter: &ExportConcurrencyLimiter,
    user: &CurrentUser,
    id: Uuid,
    dem_source: Option<DemSourceMode>,
    payload: ExportBundlePayload,
) -> Result<ExportedBundle, RouteError> {
    let _permit = limiter.try_acquire(user.id, user.role.is_admin())?;
    let options = InlayOptions::try_from(payload.options)?;
    let colors = ColorOptions::try_from(payload.colors)?;
    let palette = MaterialPalette::from(payload.palette);
    let route = get_route(db, id, user.id).await?;
    stl::export_route_bundle(
        db,
        dem,
        id,
        &route.name,
        &route.route_coords,
        payload.multicolor,
        options,
        colors,
        palette,
        dem_source,
    )
    .await
}
