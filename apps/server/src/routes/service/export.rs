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
        stl::{
            self, EphemeralTerrain, EphemeralTerrainParams, Exported3mf, ExportedBundle,
            ExportedInlayPart, InlayPart,
        },
    },
    telemetry::metrics::{ExportMetricGuard, record_export},
};
use ridge_stl::{ColorOptions, InlayOptions, MaterialPalette};
use sqlx::PgPool;
use std::time::Instant;
use uuid::Uuid;

#[tracing::instrument(name = "export.dem", skip_all, fields(route.id = %id))]
pub async fn export_route_dem(
    db: &PgPool,
    dem: &DemService,
    id: Uuid,
    user_id: Uuid,
    query: DemQuery,
) -> Result<(Vec<u8>, DemSourceUsed), RouteError> {
    let started = Instant::now();
    let result = async {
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
    .await;
    record_export_outcome("dem", started, &result);
    result
}

#[tracing::instrument(name = "export.places", skip_all, fields(route.id = %id))]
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

#[tracing::instrument(name = "export.3mf", skip_all, fields(route.id = %id))]
pub async fn export_route_3mf(
    db: &PgPool,
    dem: &DemService,
    limiter: &ExportConcurrencyLimiter,
    user: &CurrentUser,
    id: Uuid,
    dem_source: Option<DemSourceMode>,
    payload: Export3mfPayload,
) -> Result<Exported3mf, RouteError> {
    let started = Instant::now();
    let _permit = match limiter.try_acquire(user.id, user.role.is_admin()) {
        Ok(permit) => permit,
        Err(err) => {
            record_export("3mf", started.elapsed().as_secs_f64(), "rejected");
            return Err(err);
        }
    };
    let _active = ExportMetricGuard::enter("3mf");
    let result = async {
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
    .await;
    record_export_outcome("3mf", started, &result);
    result
}

#[allow(clippy::too_many_arguments)]
#[tracing::instrument(name = "export.stl", skip_all, fields(route.id = %id, ?part))]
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
    let started = Instant::now();
    let _permit = match limiter.try_acquire(user.id, user.role.is_admin()) {
        Ok(permit) => permit,
        Err(err) => {
            record_export("stl", started.elapsed().as_secs_f64(), "rejected");
            return Err(err);
        }
    };
    let _active = ExportMetricGuard::enter("stl");
    let result = async {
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
    .await;
    record_export_outcome("stl", started, &result);
    result
}

#[tracing::instrument(name = "export.bundle", skip_all, fields(route.id = %id, multicolor = payload.multicolor))]
pub async fn export_route_bundle(
    db: &PgPool,
    dem: &DemService,
    limiter: &ExportConcurrencyLimiter,
    user: &CurrentUser,
    id: Uuid,
    dem_source: Option<DemSourceMode>,
    payload: ExportBundlePayload,
) -> Result<ExportedBundle, RouteError> {
    let started = Instant::now();
    let _permit = match limiter.try_acquire(user.id, user.role.is_admin()) {
        Ok(permit) => permit,
        Err(err) => {
            record_export("bundle", started.elapsed().as_secs_f64(), "rejected");
            return Err(err);
        }
    };
    let _active = ExportMetricGuard::enter("bundle");
    let result = async {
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
    .await;
    record_export_outcome("bundle", started, &result);
    result
}

#[tracing::instrument(name = "export.demo_terrain", skip_all, fields(points = route_coords.len()))]
pub async fn sample_ephemeral_terrain(
    db: &PgPool,
    dem: &DemService,
    route_coords: &[[f32; 2]],
    params: EphemeralTerrainParams,
) -> Result<EphemeralTerrain, RouteError> {
    let started = Instant::now();
    let result = stl::export_ephemeral_terrain(db, dem, route_coords, params).await;
    record_export_outcome("demo_terrain", started, &result);
    result
}

fn record_export_outcome<T>(format: &'static str, started: Instant, result: &Result<T, RouteError>) {
    let outcome = if result.is_ok() { "ok" } else { "error" };
    record_export(format, started.elapsed().as_secs_f64(), outcome);
}
