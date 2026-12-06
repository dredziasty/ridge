use super::mapper::{require_access, require_owner_access};
use crate::{
    realtime::{
        EventAudience, RealtimeHub, RouteChangeKind, RouteChangedEvent, RouteRemovedEvent,
        RouteRemovedReason,
    },
    routes::{
        dto::{RouteShareDto, UpsertRouteSharePayload},
        error::RouteError,
        model::RouteAccess,
        repo,
    },
};
use sqlx::PgPool;
use uuid::Uuid;

fn row_to_share(row: repo::RouteShareRow) -> RouteShareDto {
    RouteShareDto {
        user_id: row.user_id.to_string(),
        username: row.username,
        display_name: row.display_name,
        permission: row.permission,
        created_at: row.created_at.to_rfc3339(),
    }
}

pub async fn list_route_shares(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<Vec<RouteShareDto>, RouteError> {
    require_owner_access(db, route_id, user_id).await?;
    let rows = repo::list_shares(db, route_id).await?;
    Ok(rows.into_iter().map(row_to_share).collect())
}

pub async fn upsert_route_share(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    owner_id: Uuid,
    payload: UpsertRouteSharePayload,
    origin_client_id: Option<&str>,
) -> Result<RouteShareDto, RouteError> {
    require_owner_access(db, route_id, owner_id).await?;
    if payload.user_id == owner_id {
        return Err(RouteError::InvalidInput(
            "Cannot share route with yourself".into(),
        ));
    }
    let permission = match payload.permission.as_str() {
        "editor" | "viewer" => payload.permission.as_str(),
        _ => {
            return Err(RouteError::InvalidInput(
                "Permission must be 'editor' or 'viewer'".into(),
            ));
        }
    };

    let row = repo::upsert_share(db, route_id, payload.user_id, permission, owner_id)
        .await?
        .ok_or(RouteError::NotFound("share_target_not_found"))?;

    realtime.publish_excluding(
        EventAudience::Users(vec![owner_id, payload.user_id]),
        origin_client_id,
        &RouteChangedEvent::new(route_id, RouteChangeKind::Shares, owner_id),
    );

    Ok(row_to_share(row))
}

pub async fn delete_route_share(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    owner_id: Uuid,
    target_user_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(), RouteError> {
    require_owner_access(db, route_id, owner_id).await?;
    if !repo::delete_share(db, route_id, target_user_id).await? {
        return Err(RouteError::NotFound("share_not_found"));
    }

    realtime.publish(
        EventAudience::Users(vec![target_user_id]),
        &RouteRemovedEvent::new(route_id, RouteRemovedReason::Unshared, owner_id),
    );
    realtime.publish_excluding(
        EventAudience::Users(vec![owner_id]),
        origin_client_id,
        &RouteChangedEvent::new(route_id, RouteChangeKind::Shares, owner_id),
    );
    Ok(())
}

pub async fn leave_shared_route(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    user_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(), RouteError> {
    let access = require_access(db, route_id, user_id).await?;
    if access == RouteAccess::Owner {
        return Err(RouteError::InvalidInput(
            "Owner cannot leave own route".into(),
        ));
    }
    let remaining_members: Vec<Uuid> = repo::find_route_member_ids(db, route_id)
        .await
        .unwrap_or_default()
        .into_iter()
        .filter(|id| *id != user_id)
        .collect();
    repo::delete_share(db, route_id, user_id).await?;

    realtime.publish_excluding(
        EventAudience::Users(vec![user_id]),
        origin_client_id,
        &RouteRemovedEvent::new(route_id, RouteRemovedReason::Left, user_id),
    );
    if !remaining_members.is_empty() {
        realtime.publish(
            EventAudience::Users(remaining_members),
            &RouteChangedEvent::new(route_id, RouteChangeKind::Shares, user_id),
        );
    }
    Ok(())
}
