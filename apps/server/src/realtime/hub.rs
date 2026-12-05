use serde::Serialize;
use std::sync::Arc;
use tokio::sync::broadcast;
use uuid::Uuid;

const DEFAULT_CHANNEL_CAPACITY: usize = 512;

pub const EVENT_PHOTO_STORAGE_CHANGED: &str = "photo_storage_changed";

#[derive(Serialize)]
struct SimpleEvent {
    #[serde(rename = "type")]
    kind: &'static str,
}

#[derive(Debug, Clone)]
pub enum EventAudience {
    Users(Vec<Uuid>),
    Admins,
}

impl EventAudience {
    pub fn includes(&self, user_id: Uuid, is_admin: bool) -> bool {
        match self {
            Self::Users(ids) => ids.contains(&user_id),
            Self::Admins => is_admin,
        }
    }
}

#[derive(Debug, Clone)]
pub struct TargetedFrame {
    pub audience: EventAudience,
    pub json: Arc<str>,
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
        if self.tx.receiver_count() == 0 {
            return;
        }
        match serde_json::to_string(event) {
            Ok(serialized) => {
                let _ = self.tx.send(TargetedFrame {
                    audience,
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
}

#[cfg(test)]
#[path = "hub_tests.rs"]
mod tests;
