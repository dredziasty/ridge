use crate::model::CacheLookup;
use std::{
    any::Any,
    collections::HashMap,
    sync::{Arc, Mutex},
};
use tokio::sync::watch;

pub type DynError = Arc<dyn Any + Send + Sync>;
pub type InFlightResult = Result<CacheLookup, DynError>;
pub type InFlightMap = Mutex<HashMap<String, watch::Sender<Option<InFlightResult>>>>;

pub struct InFlightGuard {
    key: String,
    map: Arc<InFlightMap>,
    tx: watch::Sender<Option<InFlightResult>>,
    published: bool,
}

impl InFlightGuard {
    pub fn new(
        key: String,
        map: Arc<InFlightMap>,
        tx: watch::Sender<Option<InFlightResult>>,
    ) -> Self {
        Self {
            key,
            map,
            tx,
            published: false,
        }
    }

    pub fn publish(mut self, result: InFlightResult) {
        let mut map = self.map.lock().unwrap_or_else(|e| e.into_inner());
        let _ = self.tx.send(Some(result));
        map.remove(&self.key);
        self.published = true;
    }
}

impl Drop for InFlightGuard {
    fn drop(&mut self) {
        if !self.published {
            let mut map = self.map.lock().unwrap_or_else(|e| e.into_inner());
            map.remove(&self.key);
        }
    }
}

pub fn subscribe_or_lead(
    in_flight: &InFlightMap,
    key: &str,
) -> (
    watch::Receiver<Option<InFlightResult>>,
    Option<watch::Sender<Option<InFlightResult>>>,
) {
    let mut map = in_flight.lock().unwrap_or_else(|e| e.into_inner());
    if let Some(tx) = map.get(key) {
        (tx.subscribe(), None)
    } else {
        let (tx, rx) = watch::channel(None);
        map.insert(key.to_string(), tx.clone());
        (rx, Some(tx))
    }
}
