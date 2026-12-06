use super::{
    dto::{
        AdminUserDto, DbStatsDto, DbTableStat, PhotoStorageBucketDto, PhotoStorageStatsDto,
    },
    error::AdminError,
    repo,
};
use crate::{
    auth,
    photos::{self, PhotoConfig},
    realtime::{EVENT_ADMIN_USERS_CHANGED, RealtimeHub, SessionRevokedReason},
    storage::PhotoStorage,
};
use sqlx::PgPool;
use uuid::Uuid;

pub async fn get_db_stats(db: &PgPool) -> Result<DbStatsDto, AdminError> {
    let overview = repo::fetch_db_overview(db).await?;
    let rows = repo::fetch_db_tables(db).await?;

    let mut tables_bytes = 0i64;
    let mut indexes_bytes = 0i64;
    let mut total_rows_estimate = 0i64;

    let tables = rows
        .into_iter()
        .map(|r| {
            tables_bytes += r.table_bytes;
            indexes_bytes += r.index_bytes;
            total_rows_estimate += r.row_estimate;
            DbTableStat {
                name: r.name,
                total_bytes: r.total_bytes,
                table_bytes: r.table_bytes,
                index_bytes: r.index_bytes,
                row_estimate: r.row_estimate,
            }
        })
        .collect();

    Ok(DbStatsDto {
        database_name: overview.database_name,
        total_bytes: overview.total_bytes,
        tables_bytes,
        indexes_bytes,
        total_rows_estimate,
        tables,
    })
}

pub async fn get_photo_stats(
    db: &PgPool,
    storage: &dyn PhotoStorage,
    config: &PhotoConfig,
) -> Result<PhotoStorageStatsDto, AdminError> {
    let (disk, summary) = tokio::try_join!(
        async { storage.stats().await.map_err(AdminError::from) },
        async { photos::get_photo_storage_summary(db).await.map_err(AdminError::from) },
    )?;

    Ok(PhotoStorageStatsDto {
        storage_dir: disk.location,
        dir_exists: disk.exists,
        store_original: config.store_original,
        total_bytes: disk.total_bytes,
        total_files: disk.total_files,
        route_dirs: disk.route_dirs,
        originals: PhotoStorageBucketDto::from(disk.originals),
        display: PhotoStorageBucketDto::from(disk.display),
        thumbnails: PhotoStorageBucketDto::from(disk.thumbnails),
        temp: PhotoStorageBucketDto::from(disk.temp),
        other: PhotoStorageBucketDto::from(disk.other),
        total_photos: summary.total_photos,
        routes_with_photos: summary.routes_with_photos,
        ready_photos: summary.ready_photos,
        pending_photos: summary.pending_photos,
        processing_photos: summary.processing_photos,
        failed_photos: summary.failed_photos,
        originals_in_db: summary.originals_count,
        tracked_files: summary.tracked_files,
        tracked_bytes: summary.tracked_bytes,
    })
}

pub async fn list_users(db: &PgPool) -> Result<Vec<AdminUserDto>, AdminError> {
    let rows = repo::list_users(db).await?;

    let items = rows
        .into_iter()
        .map(|r| AdminUserDto {
            id: r.id.to_string(),
            username: r.username,
            display_name: r.display_name,
            role: r.role,
            is_active: r.is_active,
            route_count: r.route_count,
            active_sessions: r.active_sessions,
            created_at: r.created_at.to_rfc3339(),
            last_login_at: r.last_login_at.map(|dt| dt.to_rfc3339()),
        })
        .collect();

    Ok(items)
}

pub async fn update_user_active(
    db: &PgPool,
    realtime: &RealtimeHub,
    admin_id: Uuid,
    target_id: Uuid,
    is_active: bool,
    origin_client_id: Option<&str>,
) -> Result<(), AdminError> {
    if target_id == admin_id && !is_active {
        return Err(AdminError::SelfDeactivation);
    }

    let updated = repo::set_user_active(db, target_id, is_active).await?;
    if !updated {
        return Err(AdminError::UserNotFound);
    }

    if !is_active {
        realtime.revoke_user_sessions(target_id, SessionRevokedReason::AccountDisabled);
    }
    realtime.notify_admins_excluding(origin_client_id, EVENT_ADMIN_USERS_CHANGED);
    Ok(())
}

pub async fn revoke_user_sessions(
    db: &PgPool,
    realtime: &RealtimeHub,
    target_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(), AdminError> {
    let exists = repo::user_exists(db, target_id).await?;
    if !exists {
        return Err(AdminError::UserNotFound);
    }

    auth::service::revoke_all_user_sessions(db, target_id).await?;
    realtime.revoke_user_sessions(target_id, SessionRevokedReason::Revoked);
    realtime.notify_admins_excluding(origin_client_id, EVENT_ADMIN_USERS_CHANGED);
    Ok(())
}
