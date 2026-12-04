use super::error::RouteError;
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use tokio::sync::{OwnedSemaphorePermit, Semaphore};
use uuid::Uuid;

pub struct ExportConcurrencyLimiter {
    global: Arc<Semaphore>,
    per_user_max: usize,
    active_by_user: Arc<Mutex<HashMap<Uuid, usize>>>,
}

pub struct ExportPermit {
    _global_permit: OwnedSemaphorePermit,
    tracked_user: Option<(Arc<Mutex<HashMap<Uuid, usize>>>, Uuid)>,
}

impl Drop for ExportPermit {
    fn drop(&mut self) {
        if let Some((map, user_id)) = self.tracked_user.take()
            && let Ok(mut guard) = map.lock()
        {
            if let Some(count) = guard.get_mut(&user_id) {
                if *count <= 1 {
                    guard.remove(&user_id);
                } else {
                    *count -= 1;
                }
            }
        }
    }
}

impl ExportConcurrencyLimiter {
    pub fn from_env() -> Self {
        let global_max = std::env::var("RIDGE_MAX_CONCURRENT_EXPORTS")
            .ok()
            .and_then(|v| v.trim().parse::<usize>().ok())
            .unwrap_or(2)
            .clamp(1, 32);

        let per_user_max = std::env::var("RIDGE_MAX_CONCURRENT_EXPORTS_PER_USER")
            .ok()
            .and_then(|v| v.trim().parse::<usize>().ok())
            .unwrap_or(1)
            .clamp(1, global_max);

        Self::new(global_max, per_user_max)
    }

    pub fn new(global_max: usize, per_user_max: usize) -> Self {
        Self {
            global: Arc::new(Semaphore::new(global_max.max(1))),
            per_user_max: per_user_max.max(1),
            active_by_user: Arc::new(Mutex::new(HashMap::new())),
        }
    }

    pub fn try_acquire(&self, user_id: Uuid, is_admin: bool) -> Result<ExportPermit, RouteError> {
        let enforce_per_user = !is_admin;

        if enforce_per_user {
            let mut guard = self
                .active_by_user
                .lock()
                .map_err(|_| RouteError::Internal("Export limiter lock poisoned".into()))?;
            let current = guard.get(&user_id).copied().unwrap_or(0);
            if current >= self.per_user_max {
                return Err(RouteError::TooManyRequests(
                    "Trwa już generowanie eksportu 3D dla Twojego konta — poczekaj chwilę i spróbuj ponownie."
                        .into(),
                ));
            }
            guard.insert(user_id, current + 1);
        }

        let global_permit = match Arc::clone(&self.global).try_acquire_owned() {
            Ok(permit) => permit,
            Err(_) => {
                if enforce_per_user
                    && let Ok(mut guard) = self.active_by_user.lock()
                    && let Some(count) = guard.get_mut(&user_id)
                {
                    if *count <= 1 {
                        guard.remove(&user_id);
                    } else {
                        *count -= 1;
                    }
                }
                return Err(RouteError::TooManyRequests(
                    "Serwer generuje teraz maksymalną liczbę eksportów 3D — spróbuj ponownie za kilka sekund."
                        .into(),
                ));
            }
        };

        Ok(ExportPermit {
            _global_permit: global_permit,
            tracked_user: enforce_per_user
                .then(|| (Arc::clone(&self.active_by_user), user_id)),
        })
    }
}

#[cfg(test)]
#[path = "export_limit_tests.rs"]
mod tests;
