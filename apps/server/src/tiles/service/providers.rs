use super::super::{
    dto::{BasemapProvider, CreateProviderDto, MapConfig, UpdateProviderDto},
    error::TileError,
    repo::{self, ProviderRow, UpdateProviderParams, UpsertProviderParams},
};
use crate::realtime::{EVENT_DB_STATS_CHANGED, EVENT_MAP_CONFIG_CHANGED, RealtimeHub};
use ridge_core::{
    RidgeCore,
    tiles::{DEM_URL, HIKING_OVERLAY_URL, MAX_ZOOM_LIMIT, MTB_OVERLAY_URL},
};
use sqlx::PgPool;

const MAX_PROVIDER_ID_LEN: usize = 64;
const MAX_PROVIDER_NAME_LEN: usize = 120;
const MAX_PROVIDER_GROUP_LEN: usize = 64;
const MAX_PROVIDER_ATTRIBUTION_LEN: usize = 240;
const DEFAULT_PROVIDER_GROUP: &str = "Własne";

pub(super) fn to_dto(r: ProviderRow) -> BasemapProvider {
    BasemapProvider {
        id: r.id,
        name: r.name,
        group: r.group_name,
        kind: r.kind,
        url: r.url,
        tile_size: r.tile_size.max(0) as u16,
        max_zoom: r.max_zoom.clamp(1, MAX_ZOOM_LIMIT as i16) as u8,
        attribution: r.attribution,
        enabled: r.enabled,
    }
}

pub async fn sync_allowed_hosts(db: &PgPool, core: &RidgeCore) -> Result<(), sqlx::Error> {
    let urls = repo::find_all_urls(db).await?;
    core.set_allowed_hosts_from_urls(urls);
    Ok(())
}

pub async fn get_map_config(
    db: &PgPool,
    trails_tiles_url: Option<String>,
) -> Result<MapConfig, TileError> {
    let rows = repo::find_all(db).await?;
    let basemaps = rows.into_iter().map(to_dto).collect();

    Ok(MapConfig {
        basemaps,
        dem_url: DEM_URL.into(),
        hiking_overlay_url: HIKING_OVERLAY_URL.into(),
        mtb_overlay_url: MTB_OVERLAY_URL.into(),
        trails_tiles_url,
    })
}

pub(super) struct ValidatedProvider {
    name: String,
    group_name: String,
    kind: String,
    url: String,
    tile_size: i16,
    max_zoom: i16,
    attribution: String,
}

fn validate_provider_id(raw_id: &str) -> Result<String, TileError> {
    let id = raw_id.trim();
    if id.is_empty() || id.len() > MAX_PROVIDER_ID_LEN {
        return Err(TileError::InvalidInput(format!(
            "Provider id must be 1–{MAX_PROVIDER_ID_LEN} characters"
        )));
    }
    if !id
        .bytes()
        .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
    {
        return Err(TileError::InvalidInput(
            "Provider id may only contain ASCII letters, digits, '-' and '_'".into(),
        ));
    }
    Ok(id.to_string())
}

pub(super) fn validate_provider_fields(
    name: &str,
    group: &str,
    kind: &str,
    url: &str,
    tile_size: u16,
    max_zoom: u8,
    attribution: &str,
) -> Result<ValidatedProvider, TileError> {
    let name = name.trim();
    if name.is_empty() || name.chars().count() > MAX_PROVIDER_NAME_LEN {
        return Err(TileError::InvalidInput(format!(
            "Provider name must be 1–{MAX_PROVIDER_NAME_LEN} characters"
        )));
    }

    let group_trimmed = group.trim();
    let group_name = if group_trimmed.is_empty() {
        DEFAULT_PROVIDER_GROUP
    } else {
        group_trimmed
    };
    if group_name.chars().count() > MAX_PROVIDER_GROUP_LEN {
        return Err(TileError::InvalidInput(format!(
            "Provider group must be at most {MAX_PROVIDER_GROUP_LEN} characters"
        )));
    }

    let kind = kind.trim();
    if kind != "raster" && kind != "vector" {
        return Err(TileError::InvalidInput(
            "Provider kind must be 'raster' or 'vector'".into(),
        ));
    }

    let url = url.trim();
    let parsed = reqwest::Url::parse(url)
        .map_err(|_| TileError::InvalidInput("Invalid provider URL".into()))?;
    if parsed.scheme() != "https" || parsed.host_str().is_none_or(str::is_empty) {
        return Err(TileError::InvalidInput(
            "Provider URL must start with https:// and include a valid host".into(),
        ));
    }
    if kind == "raster"
        && (!url.contains("{z}") || !url.contains("{x}") || !url.contains("{y}"))
    {
        return Err(TileError::InvalidInput(
            "Raster provider URL must contain {z}, {x}, and {y} placeholders".into(),
        ));
    }

    if tile_size != 256 && tile_size != 512 {
        return Err(TileError::InvalidInput(
            "tile_size must be 256 or 512".into(),
        ));
    }

    if max_zoom == 0 || max_zoom > MAX_ZOOM_LIMIT {
        return Err(TileError::InvalidInput(format!(
            "max_zoom must be between 1 and {MAX_ZOOM_LIMIT}"
        )));
    }

    let attribution = attribution.trim();
    if attribution.chars().count() > MAX_PROVIDER_ATTRIBUTION_LEN {
        return Err(TileError::InvalidInput(format!(
            "Attribution must be at most {MAX_PROVIDER_ATTRIBUTION_LEN} characters"
        )));
    }

    Ok(ValidatedProvider {
        name: name.to_string(),
        group_name: group_name.to_string(),
        kind: kind.to_string(),
        url: url.to_string(),
        tile_size: tile_size as i16,
        max_zoom: max_zoom as i16,
        attribution: attribution.to_string(),
    })
}

pub async fn create_provider(
    db: &PgPool,
    core: &RidgeCore,
    realtime: &RealtimeHub,
    dto: CreateProviderDto,
    origin_client_id: Option<&str>,
) -> Result<(), TileError> {
    let id = validate_provider_id(&dto.id)?;
    let validated = validate_provider_fields(
        &dto.name,
        &dto.group,
        &dto.kind,
        &dto.url,
        dto.tile_size,
        dto.max_zoom,
        &dto.attribution,
    )?;

    let params = UpsertProviderParams {
        id: &id,
        name: &validated.name,
        group_name: &validated.group_name,
        kind: &validated.kind,
        url: &validated.url,
        tile_size: validated.tile_size,
        max_zoom: validated.max_zoom,
        attribution: &validated.attribution,
    };

    repo::upsert(db, &params).await?;
    sync_allowed_hosts(db, core).await?;
    realtime.notify_all_excluding(origin_client_id, EVENT_MAP_CONFIG_CHANGED);
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
    Ok(())
}

pub async fn update_provider(
    db: &PgPool,
    core: &RidgeCore,
    realtime: &RealtimeHub,
    id: &str,
    dto: UpdateProviderDto,
    origin_client_id: Option<&str>,
) -> Result<BasemapProvider, TileError> {
    let validated = validate_provider_fields(
        &dto.name,
        &dto.group,
        &dto.kind,
        &dto.url,
        dto.tile_size,
        dto.max_zoom,
        &dto.attribution,
    )?;

    let params = UpdateProviderParams {
        id,
        name: &validated.name,
        group_name: &validated.group_name,
        kind: &validated.kind,
        url: &validated.url,
        tile_size: validated.tile_size,
        max_zoom: validated.max_zoom,
        attribution: &validated.attribution,
        enabled: dto.enabled,
    };

    let row = repo::update(db, &params)
        .await?
        .ok_or(TileError::NotFound)?;

    sync_allowed_hosts(db, core).await?;
    realtime.notify_all_excluding(origin_client_id, EVENT_MAP_CONFIG_CHANGED);
    Ok(to_dto(row))
}

pub async fn toggle_provider(
    db: &PgPool,
    realtime: &RealtimeHub,
    id: &str,
    enabled: bool,
    origin_client_id: Option<&str>,
) -> Result<(), TileError> {
    if !repo::set_enabled(db, id, enabled).await? {
        return Err(TileError::NotFound);
    }
    realtime.notify_all_excluding(origin_client_id, EVENT_MAP_CONFIG_CHANGED);
    Ok(())
}

pub async fn delete_provider(
    db: &PgPool,
    core: &RidgeCore,
    realtime: &RealtimeHub,
    id: &str,
    origin_client_id: Option<&str>,
) -> Result<(), TileError> {
    if !repo::delete(db, id).await? {
        return Err(TileError::NotFound);
    }
    sync_allowed_hosts(db, core).await?;
    realtime.notify_all_excluding(origin_client_id, EVENT_MAP_CONFIG_CHANGED);
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
    Ok(())
}
