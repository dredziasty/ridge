use super::{EVENT_PHOTO_STORAGE_CHANGED, EventAudience, RealtimeHub};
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
    assert!(frame.audience.includes(user_a, false));
    assert!(frame.audience.includes(user_b, true));
    assert!(!frame.audience.includes(user_c, false));
    assert!(!frame.audience.includes(user_c, true));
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
    assert!(frame.audience.includes(admin_id, true));
    assert!(!frame.audience.includes(regular_id, false));
    assert_eq!(
        frame.json.as_ref(),
        r#"{"type":"photo_storage_changed"}"#
    );
}
