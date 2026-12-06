use super::events::{SessionRevokedEvent, SessionRevokedReason};
use serde::Serialize;
use std::sync::Arc;
use tokio::sync::broadcast;
use uuid::Uuid;

const DEFAULT_CHANNEL_CAPACITY: usize = 1024;

#[derive(Serialize)]
struct SimpleEvent {
    #[serde(rename = "type")]
    kind: &'static str,
}

#[derive(Debug, Clone)]
pub enum EventAudience {
    Users(Vec<Uuid>),
    Admins,
    All,
}

impl EventAudience {
    pub fn includes(&self, user_id: Uuid, is_admin: bool) -> bool {
        match self {
            Self::Users(ids) => ids.contains(&user_id),
            Self::Admins => is_admin,
            Self::All => true,
        }
    }
}

#[derive(Debug, Clone)]
pub struct TargetedFrame {
    pub audience: EventAudience,
    pub exclude_client_id: Option<Arc<str>>,
    pub disconnect_after: bool,
    pub json: Arc<str>,
}

impl TargetedFrame {
    pub fn should_deliver(
        &self,
        user_id: Uuid,
        is_admin: bool,
        client_id: Option<&str>,
    ) -> bool {
        if !self.audience.includes(user_id, is_admin) {
            return false;
        }
        if let (Some(excluded), Some(current)) = (self.exclude_client_id.as_deref(), client_id)
            && excluded == current
        {
            return false;
        }
        true
    }
}

pub struct RealtimeHub {
    tx: broadcast::Sender<TargetedFrame>,
}

impl Default for RealtimeHub {
    fn default() -> Self {
        Self::new()
    }
}

impl RealtimeHub {
    pub fn new() -> Self {
        let (tx, _) = broadcast::channel(DEFAULT_CHANNEL_CAPACITY);
        Self { tx }
    }

    pub fn publish<T: Serialize>(&self, audience: EventAudience, event: &T) {
        self.publish_internal(audience, None, false, event);
    }

    pub fn publish_excluding<T: Serialize>(
        &self,
        audience: EventAudience,
        exclude_client_id: Option<&str>,
        event: &T,
    ) {
        self.publish_internal(audience, exclude_client_id, false, event);
    }

    fn publish_internal<T: Serialize>(
        &self,
        audience: EventAudience,
        exclude_client_id: Option<&str>,
        disconnect_after: bool,
        event: &T,
    ) {
        if self.tx.receiver_count() == 0 {
            return;
        }
        match serde_json::to_string(event) {
            Ok(serialized) => {
                let _ = self.tx.send(TargetedFrame {
                    audience,
                    exclude_client_id: exclude_client_id.map(Arc::from),
                    disconnect_after,
                    json: Arc::from(serialized),
                });
            }
            Err(err) => {
                tracing::warn!(error = %err, "Failed to serialize realtime event");
            }
        }
    }

    pub fn subscribe(&self) -> broadcast::Receiver<TargetedFrame> {
        self.tx.subscribe()
    }

    pub fn notify_admins(&self, event_type: &'static str) {
        self.publish(EventAudience::Admins, &SimpleEvent { kind: event_type });
    }

    pub fn notify_admins_excluding(
        &self,
        exclude_client_id: Option<&str>,
        event_type: &'static str,
    ) {
        self.publish_excluding(
            EventAudience::Admins,
            exclude_client_id,
            &SimpleEvent { kind: event_type },
        );
    }

    pub fn notify_users_excluding(
        &self,
        user_ids: Vec<Uuid>,
        exclude_client_id: Option<&str>,
        event_type: &'static str,
    ) {
        if user_ids.is_empty() {
            return;
        }
        self.publish_excluding(
            EventAudience::Users(user_ids),
            exclude_client_id,
            &SimpleEvent { kind: event_type },
        );
    }

    pub fn notify_all_excluding(
        &self,
        exclude_client_id: Option<&str>,
        event_type: &'static str,
    ) {
        self.publish_excluding(
            EventAudience::All,
            exclude_client_id,
            &SimpleEvent { kind: event_type },
        );
    }

    pub fn revoke_user_sessions(&self, user_id: Uuid, reason: SessionRevokedReason) {
        self.publish_internal(
            EventAudience::Users(vec![user_id]),
            None,
            true,
            &SessionRevokedEvent::new(reason),
        );
    }
}

#[cfg(test)]
#[path = "hub_tests.rs"]
mod tests;
