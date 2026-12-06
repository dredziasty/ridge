use super::{
    mapper::{require_access, require_edit_access},
    notify_route_members_changed,
};
use crate::{
    realtime::{EVENT_DB_STATS_CHANGED, RealtimeHub, RouteChangeKind},
    routes::{
        dto::{CreateRoutePrintPayload, RoutePrintEntry, StudioConfigDto},
        error::RouteError,
        repo::{self, InsertPrintParams},
    },
};
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

fn row_to_print(row: repo::RoutePrintRow) -> RoutePrintEntry {
    RoutePrintEntry {
        id: row.id.to_string(),
        route_id: row.route_id.to_string(),
        label: row.label,
        mode: row.mode,
        preset_name: row.preset_name,
        dimensions_mm: row.dimensions_mm,
        notes: row.notes,
        studio_config: row
            .studio_config
            .map(|j| StudioConfigDto::from_value(j.0)),
        printed_at: row.printed_at.to_rfc3339(),
    }
}

pub async fn list_route_prints(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<Vec<RoutePrintEntry>, RouteError> {
    require_access(db, route_id, user_id).await?;
    let rows = repo::list_prints(db, route_id).await?;
    Ok(rows.into_iter().map(row_to_print).collect())
}

pub async fn create_route_print(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    user_id: Uuid,
    payload: CreateRoutePrintPayload,
    origin_client_id: Option<&str>,
) -> Result<RoutePrintEntry, RouteError> {
    require_edit_access(db, route_id, user_id).await?;

    let label = payload.label.trim();
    if label.is_empty() {
        return Err(RouteError::InvalidInput(
            "Print label cannot be empty".into(),
        ));
    }
    let mode = match payload.mode.as_str() {
        "inlay" | "multicolor" => payload.mode.as_str(),
        _ => "inlay",
    };

    let printed_at = match payload.printed_at.as_deref() {
        Some(raw) if !raw.trim().is_empty() => Some(
            DateTime::parse_from_rfc3339(raw)
                .map(|dt| dt.with_timezone(&Utc))
                .map_err(|_| RouteError::InvalidInput("Invalid printed_at timestamp".into()))?,
        ),
        _ => None,
    };

    let preset_name = payload
        .preset_name
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty());
    let dimensions_mm = payload
        .dimensions_mm
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty());
    let notes = payload.notes.trim();
    let studio_config_val = payload.studio_config.map(StudioConfigDto::into_value);

    let row = repo::insert_print(
        db,
        InsertPrintParams {
            route_id,
            label,
            mode,
            preset_name,
            dimensions_mm,
            notes,
            studio_config: studio_config_val.as_ref(),
            printed_at,
            clear_planned: payload.clear_planned,
        },
    )
    .await?
    .ok_or(RouteError::NotFound("route_not_found"))?;

    let entry = row_to_print(row);
    notify_route_members_changed(
        db,
        realtime,
        route_id,
        RouteChangeKind::Prints,
        user_id,
        origin_client_id,
    )
    .await;
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
    Ok(entry)
}

pub async fn delete_route_print(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    print_id: Uuid,
    user_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(), RouteError> {
    require_edit_access(db, route_id, user_id).await?;
    if !repo::delete_print(db, route_id, print_id).await? {
        return Err(RouteError::NotFound("print_not_found"));
    }
    notify_route_members_changed(
        db,
        realtime,
        route_id,
        RouteChangeKind::Prints,
        user_id,
        origin_client_id,
    )
    .await;
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
    Ok(())
}

pub async fn save_studio_config(
    db: &PgPool,
    id: Uuid,
    user_id: Uuid,
    config: StudioConfigDto,
) -> Result<(), RouteError> {
    require_access(db, id, user_id).await?;
    let val = config.into_value();
    repo::upsert_studio_config(db, id, user_id, &val).await?;
    Ok(())
}
