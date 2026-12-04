use std::collections::VecDeque;
use std::sync::Mutex;
use std::time::{Duration, Instant};

const JWKS_FORCE_REFRESH_COOLDOWN: Duration = Duration::from_secs(30);
const BACKCHANNEL_WINDOW: Duration = Duration::from_secs(60);
const BACKCHANNEL_MAX_PER_MIN: usize = 120;

/// Guards OIDC back-channel logout and JWKS force-refresh paths against unauthenticated
/// DoS / cache-busting amplification.
pub(super) struct OidcGuard {
    last_jwks_force_refresh: Mutex<Option<Instant>>,
    backchannel_hits: Mutex<VecDeque<Instant>>,
}

impl OidcGuard {
    pub(super) fn new() -> Self {
        Self {
            last_jwks_force_refresh: Mutex::new(None),
            backchannel_hits: Mutex::new(VecDeque::new()),
        }
    }

    pub(super) fn allow_backchannel_request(&self) -> bool {
        let Ok(mut hits) = self.backchannel_hits.lock() else {
            return false;
        };
        let now = Instant::now();
        while let Some(&front) = hits.front() {
            if now.duration_since(front) > BACKCHANNEL_WINDOW {
                hits.pop_front();
            } else {
                break;
            }
        }
        if hits.len() >= BACKCHANNEL_MAX_PER_MIN {
            return false;
        }
        hits.push_back(now);
        true
    }

    pub(super) fn try_claim_jwks_force_refresh(&self) -> bool {
        let Ok(mut last) = self.last_jwks_force_refresh.lock() else {
            return false;
        };
        let now = Instant::now();
        if last.is_some_and(|ts| now.duration_since(ts) < JWKS_FORCE_REFRESH_COOLDOWN) {
            return false;
        }
        *last = Some(now);
        true
    }
}
