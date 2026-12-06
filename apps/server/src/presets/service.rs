use super::{
    dto::{
        CreatePresetPayload, StudioConfigDto, StudioPresetDto, ToleranceTestOptionsDto,
        UpdatePresetPayload,
    },
    error::PresetError,
    repo::{self, PresetRow},
};
use crate::{
    auth::CurrentUser,
    realtime::{
        EVENT_DB_STATS_CHANGED, EventAudience, PresetScope, PresetsChangedEvent, RealtimeHub,
    },
    routes::ExportConcurrencyLimiter,
};
use ridge_stl::{InlayOptions, generate_tolerance_test_stl};
use sqlx::PgPool;
use uuid::Uuid;

pub struct ExportedToleranceTest {
    pub filename: String,
    pub bytes: Vec<u8>,
}

fn map_row(row: PresetRow, user: &CurrentUser) -> StudioPresetDto {
    let is_system = row.user_id.is_none();
    let can_edit = if is_system {
        user.role.is_admin()
    } else {
        row.user_id == Some(user.id)
    };

    StudioPresetDto {
        id: row.id.to_string(),
        name: row.name,
        description: row.description,
        is_default: row.is_default,
        is_system,
        can_edit,
        config: StudioConfigDto::from_value(row.config.0),
        created_at: row.created_at.to_rfc3339(),
        updated_at: row.updated_at.to_rfc3339(),
    }
}

pub async fn list_presets(
    db: &PgPool,
    user: &CurrentUser,
) -> Result<Vec<StudioPresetDto>, PresetError> {
    let rows = repo::find_all_for_user(db, user.id).await?;
    Ok(rows.into_iter().map(|r| map_row(r, user)).collect())
}

fn publish_preset_changed(
    realtime: &RealtimeHub,
    owner_user_id: Option<Uuid>,
    preset_id: Uuid,
    origin_client_id: Option<&str>,
) {
    let (audience, scope) = match owner_user_id {
        Some(uid) => (EventAudience::Users(vec![uid]), PresetScope::User),
        None => (EventAudience::All, PresetScope::System),
    };
    realtime.publish_excluding(
        audience,
        origin_client_id,
        &PresetsChangedEvent::new(scope, preset_id),
    );
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
}

pub async fn create_preset(
    db: &PgPool,
    realtime: &RealtimeHub,
    user: &CurrentUser,
    payload: CreatePresetPayload,
    origin_client_id: Option<&str>,
) -> Result<StudioPresetDto, PresetError> {
    if payload.is_system && !user.role.is_admin() {
        return Err(PresetError::Forbidden("system_preset_create_forbidden"));
    }

    let name = payload.name.trim();
    if name.is_empty() || name.chars().count() > 64 {
        return Err(PresetError::InvalidInput("invalid_preset_name".into()));
    }
    let description = payload.description.trim();
    if description.chars().count() > 160 {
        return Err(PresetError::InvalidInput(
            "invalid_preset_description".into(),
        ));
    }

    let owner_user_id = if payload.is_system {
        None
    } else {
        Some(user.id)
    };

    let config_value = payload.config.into_value();
    let mut tx = db.begin().await?;
    if payload.is_default {
        repo::clear_default_in_scope(&mut tx, owner_user_id, None).await?;
    }
    let row = repo::insert_in_tx(
        &mut tx,
        owner_user_id,
        name,
        description,
        payload.is_default,
        &config_value,
    )
    .await?;
    tx.commit().await?;

    let preset_id = row.id;
    publish_preset_changed(realtime, owner_user_id, preset_id, origin_client_id);
    Ok(map_row(row, user))
}

pub async fn update_preset(
    db: &PgPool,
    realtime: &RealtimeHub,
    id: Uuid,
    user: &CurrentUser,
    payload: UpdatePresetPayload,
    origin_client_id: Option<&str>,
) -> Result<StudioPresetDto, PresetError> {
    let existing = repo::find_by_id(db, id)
        .await?
        .ok_or(PresetError::NotFound)?;

    match existing.user_id {
        Some(owner_id) if owner_id != user.id => return Err(PresetError::NotFound),
        None if !user.role.is_admin() => {
            return Err(PresetError::Forbidden("system_preset_read_only"));
        }
        _ => {}
    }

    let trimmed_name = match payload.name {
        Some(raw) => {
            let t = raw.trim().to_string();
            if t.is_empty() || t.chars().count() > 64 {
                return Err(PresetError::InvalidInput("invalid_preset_name".into()));
            }
            Some(t)
        }
        None => None,
    };

    let trimmed_desc = match payload.description {
        Some(raw) => {
            let t = raw.trim().to_string();
            if t.chars().count() > 160 {
                return Err(PresetError::InvalidInput(
                    "invalid_preset_description".into(),
                ));
            }
            Some(t)
        }
        None => None,
    };

    let config_value = payload.config.map(StudioConfigDto::into_value);

    let mut tx = db.begin().await?;
    if payload.is_default == Some(true) {
        repo::clear_default_in_scope(&mut tx, existing.user_id, Some(id)).await?;
    }
    let row = repo::update_in_tx(
        &mut tx,
        id,
        trimmed_name.as_deref(),
        trimmed_desc.as_deref(),
        payload.is_default,
        config_value.as_ref(),
    )
    .await?
    .ok_or(PresetError::NotFound)?;
    tx.commit().await?;

    publish_preset_changed(realtime, existing.user_id, id, origin_client_id);
    Ok(map_row(row, user))
}

pub async fn delete_preset(
    db: &PgPool,
    realtime: &RealtimeHub,
    id: Uuid,
    user: &CurrentUser,
    origin_client_id: Option<&str>,
) -> Result<(), PresetError> {
    let existing = repo::find_by_id(db, id)
        .await?
        .ok_or(PresetError::NotFound)?;

    match existing.user_id {
        Some(owner_id) if owner_id != user.id => return Err(PresetError::NotFound),
        None if !user.role.is_admin() => {
            return Err(PresetError::Forbidden("system_preset_delete_forbidden"));
        }
        _ => {}
    }

    if !repo::delete(db, id).await? {
        return Err(PresetError::NotFound);
    }
    publish_preset_changed(realtime, existing.user_id, id, origin_client_id);
    Ok(())
}

pub async fn export_tolerance_test(
    export_limiter: &ExportConcurrencyLimiter,
    user: &CurrentUser,
    options_dto: ToleranceTestOptionsDto,
) -> Result<ExportedToleranceTest, PresetError> {
    let _permit = export_limiter
        .try_acquire(user.id, user.role.is_admin())
        .map_err(|err| PresetError::TooManyRequests(err.to_string()))?;
    let options = InlayOptions::try_from(options_dto)?;
    let bytes = tokio::task::spawn_blocking(move || {
        generate_tolerance_test_stl(&options)
            .map_err(|err| PresetError::InvalidInput(err.to_string()))
    })
    .await
    .map_err(|err| PresetError::Internal(format!("Tolerance test STL task failed: {err}")))??;

    Ok(ExportedToleranceTest {
        filename: "ridge-test-pasowania-25x25.stl".into(),
        bytes,
    })
}
