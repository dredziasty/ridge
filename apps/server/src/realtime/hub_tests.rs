use super::{EventAudience, RealtimeHub};
use crate::realtime::events::{
    EVENT_MAP_CONFIG_CHANGED, EVENT_PHOTO_STORAGE_CHANGED, PhotoDeletedEvent, PhotosMatchedEvent,
    PresetScope, PresetsChangedEvent, RouteChangeKind, RouteChangedEvent, RouteRemovedEvent,
    RouteRemovedReason, SessionRevokedReason, sanitize_client_id,
};
use serde::Serialize;
use uuid::Uuid;

#[derive(Serialize)]
struct DummyEvent {
    #[serde(rename = "type")]
    kind: &'static str,
    value: u32,
}

#[tokio::test]
async fn hub_delivers_serialized_frame_and_filters_audience() {
    let hub = RealtimeHub::new();
    let mut rx = hub.subscribe();
    let user_a = Uuid::now_v7();
    let user_b = Uuid::now_v7();
    let user_c = Uuid::now_v7();

    hub.publish(
        EventAudience::Users(vec![user_a, user_b]),
        &DummyEvent {
            kind: "demo",
            value: 42,
        },
    );

    let frame = rx.recv().await.expect("should receive frame");
    assert!(frame.should_deliver(user_a, false, None));
    assert!(frame.should_deliver(user_b, true, Some("tab-1")));
    assert!(!frame.should_deliver(user_c, false, None));
    assert!(!frame.should_deliver(user_c, true, None));
    assert!(!frame.disconnect_after);
    assert_eq!(frame.json.as_ref(), r#"{"type":"demo","value":42}"#);
}

#[tokio::test]
async fn hub_notify_admins_targets_only_admin_clients() {
    let hub = RealtimeHub::new();
    let mut rx = hub.subscribe();
    let admin_id = Uuid::now_v7();
    let regular_id = Uuid::now_v7();

    hub.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);

    let frame = rx.recv().await.expect("should receive admin frame");
    assert!(frame.should_deliver(admin_id, true, Some("admin-tab")));
    assert!(!frame.should_deliver(regular_id, false, Some("user-tab")));
    assert_eq!(frame.json.as_ref(), r#"{"type":"photo_storage_changed"}"#);
}

#[tokio::test]
async fn hub_notify_all_excludes_origin_client_only() {
    let hub = RealtimeHub::new();
    let mut rx = hub.subscribe();
    let user_a = Uuid::now_v7();
    let user_b = Uuid::now_v7();

    hub.notify_all_excluding(Some("device-a1"), EVENT_MAP_CONFIG_CHANGED);

    let frame = rx.recv().await.expect("should receive global frame");
    // Same user on originating tab is suppressed.
    assert!(!frame.should_deliver(user_a, true, Some("device-a1")));
    // Same user on another device / tab receives the frame.
    assert!(frame.should_deliver(user_a, true, Some("device-a2")));
    // Clients without a client_id also receive the frame.
    assert!(frame.should_deliver(user_a, false, None));
    // Other users receive the frame.
    assert!(frame.should_deliver(user_b, false, Some("mobile-1")));
    assert_eq!(frame.json.as_ref(), r#"{"type":"map_config_changed"}"#);
}

#[tokio::test]
async fn hub_revoke_user_sessions_sets_disconnect_after_and_ignores_client_exclusion() {
    let hub = RealtimeHub::new();
    let mut rx = hub.subscribe();
    let target = Uuid::now_v7();
    let other = Uuid::now_v7();

    hub.revoke_user_sessions(target, SessionRevokedReason::AccountDisabled);

    let frame = rx.recv().await.expect("should receive revoke frame");
    assert!(frame.disconnect_after);
    assert!(frame.should_deliver(target, false, Some("any-client")));
    assert!(!frame.should_deliver(other, true, Some("admin-client")));
    assert_eq!(
        frame.json.as_ref(),
        r#"{"type":"session_revoked","reason":"account_disabled"}"#
    );
}

#[test]
fn sanitize_client_id_validates_charset_and_length() {
    assert_eq!(
        sanitize_client_id("  abc-123_XYZ "),
        Some("abc-123_XYZ".to_string())
    );
    assert_eq!(sanitize_client_id(""), None);
    assert_eq!(sanitize_client_id("   "), None);
    assert_eq!(sanitize_client_id("bad/id"), None);
    assert_eq!(sanitize_client_id("bad id"), None);
    assert_eq!(sanitize_client_id(&"a".repeat(64)), Some("a".repeat(64)));
    assert_eq!(sanitize_client_id(&"a".repeat(65)), None);
}

#[test]
fn typed_realtime_events_serialize_with_expected_schema() {
    let route_id = Uuid::nil();
    let actor_id = Uuid::nil();
    let photo_id = Uuid::nil();
    let preset_id = Uuid::nil();

    let changed = serde_json::to_value(RouteChangedEvent::new(
        route_id,
        RouteChangeKind::Geometry,
        actor_id,
    ))
    .unwrap();
    assert_eq!(changed["type"], "route_changed");
    assert_eq!(changed["kind"], "geometry");
    assert_eq!(changed["route_id"], route_id.to_string());
    assert_eq!(changed["actor_user_id"], actor_id.to_string());

    let removed = serde_json::to_value(RouteRemovedEvent::new(
        route_id,
        RouteRemovedReason::Unshared,
        actor_id,
    ))
    .unwrap();
    assert_eq!(removed["type"], "route_removed");
    assert_eq!(removed["reason"], "unshared");

    let preset = serde_json::to_value(PresetsChangedEvent::new(PresetScope::System, preset_id))
        .unwrap();
    assert_eq!(preset["type"], "presets_changed");
    assert_eq!(preset["scope"], "system");

    let deleted = serde_json::to_value(PhotoDeletedEvent::new(route_id, photo_id)).unwrap();
    assert_eq!(deleted["type"], "photo_deleted");
    assert_eq!(deleted["photo_id"], photo_id.to_string());

    let matched = serde_json::to_value(PhotosMatchedEvent::new(route_id, 7)).unwrap();
    assert_eq!(matched["type"], "photos_matched");
    assert_eq!(matched["matched_count"], 7);
}
