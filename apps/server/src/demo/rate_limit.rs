use super::{config::DemoConfig, error::DemoError};
use std::{
    collections::HashMap,
    hash::Hash,
    net::{IpAddr, Ipv4Addr, Ipv6Addr},
    sync::{Arc, Mutex},
    time::Instant,
};
use tokio::sync::{OwnedSemaphorePermit, Semaphore};

const MAX_BUCKETS_PER_MAP: usize = 8_192;
const PRUNE_THRESHOLD: usize = 1_024;
const CONCURRENCY_RETRY_AFTER_SECS: u64 = 3;

/// Safely extracts and normalizes the client IP address for rate limiting.
///
/// Proxy headers (`CF-Connecting-IP`, `X-Forwarded-For`) are strictly ignored unless
/// `trust_proxy` is enabled. When `trust_proxy` is enabled, `CF-Connecting-IP` takes
/// precedence, followed by the rightmost valid IP in `X-Forwarded-For` (appended by the
/// trusted edge proxy, preventing client spoofing of leftmost entries).
pub fn extract_client_ip(
    cf_connecting_ip: Option<&str>,
    x_forwarded_for: Option<&str>,
    peer_ip: Option<IpAddr>,
    trust_proxy: bool,
) -> IpAddr {
    let raw_ip = if trust_proxy {
        parse_single_ip(cf_connecting_ip)
            .or_else(|| parse_rightmost_forwarded_ip(x_forwarded_for))
            .or(peer_ip)
            .unwrap_or(IpAddr::V4(Ipv4Addr::UNSPECIFIED))
    } else {
        peer_ip.unwrap_or(IpAddr::V4(Ipv4Addr::UNSPECIFIED))
    };

    normalize_rate_limit_ip(raw_ip)
}

fn parse_single_ip(raw: Option<&str>) -> Option<IpAddr> {
    raw.map(str::trim)
        .filter(|s| !s.is_empty())
        .and_then(|s| s.parse::<IpAddr>().ok())
}

fn parse_rightmost_forwarded_ip(raw: Option<&str>) -> Option<IpAddr> {
    raw?.rsplit(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .find_map(|s| s.parse::<IpAddr>().ok())
}

/// Normalizes IPv4-mapped IPv6 addresses to IPv4 and collapses native IPv6 addresses
/// to their `/64` prefix so a single residential allocation cannot bypass per-IP limits
/// by rotating interface-identifier host bits.
pub fn normalize_rate_limit_ip(ip: IpAddr) -> IpAddr {
    match ip {
        IpAddr::V4(v4) => IpAddr::V4(v4),
        IpAddr::V6(v6) => {
            if let Some(v4) = v6.to_ipv4_mapped() {
                IpAddr::V4(v4)
            } else {
                let masked = u128::from(v6) & !0xffff_ffff_ffff_ffff_u128;
                IpAddr::V6(Ipv6Addr::from(masked))
            }
        }
    }
}

#[derive(Debug, Clone, Copy)]
struct BucketSpec {
    capacity: f64,
    refill_per_sec: f64,
}

impl BucketSpec {
    fn per_minute(rpm: u32) -> Self {
        let cap = f64::from(rpm.max(1));
        Self {
            capacity: cap,
            refill_per_sec: cap / 60.0,
        }
    }
}

#[derive(Debug, Clone, Copy)]
struct BucketState {
    tokens: f64,
    last_refill: Instant,
}

impl BucketState {
    fn refilled_tokens(&self, spec: BucketSpec, now: Instant) -> f64 {
        let elapsed = now.saturating_duration_since(self.last_refill).as_secs_f64();
        (self.tokens + elapsed * spec.refill_per_sec).min(spec.capacity)
    }
}

struct TokenBucketMap<K> {
    spec: BucketSpec,
    buckets: Mutex<HashMap<K, BucketState>>,
}

impl<K: Eq + Hash + Clone> TokenBucketMap<K> {
    fn new(spec: BucketSpec) -> Self {
        Self {
            spec,
            buckets: Mutex::new(HashMap::new()),
        }
    }

    fn peek_retry_after(&self, key: &K, now: Instant) -> Option<u64> {
        let guard = self
            .buckets
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        let state = guard.get(key)?;
        let available = state.refilled_tokens(self.spec, now);
        if available >= 1.0 {
            None
        } else {
            Some(retry_after_secs(available, self.spec))
        }
    }

    fn try_take(&self, key: &K, now: Instant) -> Result<(), u64> {
        let mut guard = self
            .buckets
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());

        if guard.len() >= PRUNE_THRESHOLD {
            let spec = self.spec;
            guard.retain(|_, state| state.refilled_tokens(spec, now) < spec.capacity - 1e-6);
            if guard.len() >= MAX_BUCKETS_PER_MAP {
                let oldest_key = guard
                    .iter()
                    .min_by_key(|(_, state)| state.last_refill)
                    .map(|(k, _)| k.clone());
                if let Some(evict) = oldest_key {
                    guard.remove(&evict);
                }
            }
        }

        let entry = guard.entry(key.clone()).or_insert(BucketState {
            tokens: self.spec.capacity,
            last_refill: now,
        });
        let available = entry.refilled_tokens(self.spec, now);
        if available < 1.0 {
            entry.tokens = available;
            entry.last_refill = now;
            return Err(retry_after_secs(available, self.spec));
        }

        entry.tokens = available - 1.0;
        entry.last_refill = now;
        Ok(())
    }
}

fn retry_after_secs(available_tokens: f64, spec: BucketSpec) -> u64 {
    let deficit = (1.0 - available_tokens).max(0.0);
    (deficit / spec.refill_per_sec).ceil().max(1.0) as u64
}

pub struct DemoRateLimiter {
    session_by_ip: TokenBucketMap<IpAddr>,
    routing_by_ip: TokenBucketMap<IpAddr>,
    routing_by_session: TokenBucketMap<String>,
    terrain_by_ip: TokenBucketMap<IpAddr>,
    terrain_by_session: TokenBucketMap<String>,
    concurrency: Arc<Semaphore>,
}

impl DemoRateLimiter {
    pub fn from_config(config: &DemoConfig) -> Self {
        Self {
            session_by_ip: TokenBucketMap::new(BucketSpec::per_minute(config.session_rpm_per_ip)),
            routing_by_ip: TokenBucketMap::new(BucketSpec::per_minute(config.routing_rpm_per_ip)),
            routing_by_session: TokenBucketMap::new(BucketSpec::per_minute(
                config.routing_rpm_per_session,
            )),
            terrain_by_ip: TokenBucketMap::new(BucketSpec::per_minute(config.terrain_rpm_per_ip)),
            terrain_by_session: TokenBucketMap::new(BucketSpec::per_minute(
                config.terrain_rpm_per_session,
            )),
            concurrency: Arc::new(Semaphore::new(config.max_concurrent.max(1))),
        }
    }

    pub fn check_session_ip(&self, ip: IpAddr, now: Instant) -> Result<(), DemoError> {
        self.session_by_ip
            .try_take(&ip, now)
            .map_err(|retry_after_secs| DemoError::RateLimited { retry_after_secs })
    }

    pub fn check_routing(
        &self,
        ip: IpAddr,
        session_id: &str,
        now: Instant,
    ) -> Result<(), DemoError> {
        check_pair(&self.routing_by_ip, &self.routing_by_session, ip, session_id, now)
    }

    pub fn check_terrain(
        &self,
        ip: IpAddr,
        session_id: &str,
        now: Instant,
    ) -> Result<(), DemoError> {
        check_pair(&self.terrain_by_ip, &self.terrain_by_session, ip, session_id, now)
    }

    pub fn try_acquire_concurrency(&self) -> Result<OwnedSemaphorePermit, DemoError> {
        Arc::clone(&self.concurrency)
            .try_acquire_owned()
            .map_err(|_| DemoError::ConcurrencyLimited {
                retry_after_secs: CONCURRENCY_RETRY_AFTER_SECS,
            })
    }
}

fn check_pair(
    by_ip: &TokenBucketMap<IpAddr>,
    by_session: &TokenBucketMap<String>,
    ip: IpAddr,
    session_id: &str,
    now: Instant,
) -> Result<(), DemoError> {
    let session_key = session_id.to_string();
    let ip_wait = by_ip.peek_retry_after(&ip, now);
    let session_wait = by_session.peek_retry_after(&session_key, now);
    if let Some(wait) = match (ip_wait, session_wait) {
        (Some(a), Some(b)) => Some(a.max(b)),
        (Some(a), None) | (None, Some(a)) => Some(a),
        (None, None) => None,
    } {
        return Err(DemoError::RateLimited {
            retry_after_secs: wait,
        });
    }

    by_ip
        .try_take(&ip, now)
        .map_err(|retry_after_secs| DemoError::RateLimited { retry_after_secs })?;
    by_session
        .try_take(&session_key, now)
        .map_err(|retry_after_secs| DemoError::RateLimited { retry_after_secs })?;
    Ok(())
}
