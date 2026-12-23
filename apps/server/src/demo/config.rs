use sha2::{Digest, Sha256};

pub const DEFAULT_TURNSTILE_VERIFY_URL: &str =
    "https://challenges.cloudflare.com/turnstile/v0/siteverify";
pub const DEMO_SESSION_COOKIE_NAME: &str = "demo_session";
pub const DEMO_TERRAIN_MAX_BODY_BYTES: usize = 256 * 1024;
pub const DEMO_SESSION_MAX_BODY_BYTES: usize = 8 * 1024;
pub const DEFAULT_SESSION_TTL_SECS: u64 = 3600;
pub const DEFAULT_MAX_ROUTING_DISTANCE_KM: f64 = 35.0;
pub const DEFAULT_MAX_TERRAIN_SPAN_KM: f64 = 40.0;
pub const DEFAULT_MAX_TERRAIN_POINTS: usize = 2000;
pub const DEFAULT_MAX_TERRAIN_GRID: usize = 220;
pub const DEFAULT_MAX_CONCURRENT: usize = 2;
pub const DEFAULT_SESSION_RPM_PER_IP: u32 = 10;
pub const DEFAULT_ROUTING_RPM_PER_IP: u32 = 30;
pub const DEFAULT_ROUTING_RPM_PER_SESSION: u32 = 20;
pub const DEFAULT_TERRAIN_RPM_PER_IP: u32 = 10;
pub const DEFAULT_TERRAIN_RPM_PER_SESSION: u32 = 6;

const MIN_SESSION_SECRET_LEN: usize = 32;

#[derive(Debug, Clone)]
pub struct DemoConfig {
    pub enabled: bool,
    pub turnstile_site_key: Option<String>,
    pub turnstile_secret_key: Option<String>,
    pub turnstile_verify_url: String,
    pub turnstile_expected_hostname: Option<String>,
    pub session_secret: [u8; 32],
    pub session_ttl_secs: u64,
    pub cookie_secure: bool,
    pub trust_proxy: bool,
    pub max_routing_distance_km: f64,
    pub max_terrain_span_km: f64,
    pub max_terrain_points: usize,
    pub max_terrain_grid: usize,
    pub max_concurrent: usize,
    pub session_rpm_per_ip: u32,
    pub routing_rpm_per_ip: u32,
    pub routing_rpm_per_session: u32,
    pub terrain_rpm_per_ip: u32,
    pub terrain_rpm_per_session: u32,
}

impl DemoConfig {
    pub fn disabled(cookie_secure: bool, trust_proxy: bool) -> Self {
        Self {
            enabled: false,
            turnstile_site_key: None,
            turnstile_secret_key: None,
            turnstile_verify_url: DEFAULT_TURNSTILE_VERIFY_URL.to_string(),
            turnstile_expected_hostname: None,
            session_secret: [0u8; 32],
            session_ttl_secs: DEFAULT_SESSION_TTL_SECS,
            cookie_secure,
            trust_proxy,
            max_routing_distance_km: DEFAULT_MAX_ROUTING_DISTANCE_KM,
            max_terrain_span_km: DEFAULT_MAX_TERRAIN_SPAN_KM,
            max_terrain_points: DEFAULT_MAX_TERRAIN_POINTS,
            max_terrain_grid: DEFAULT_MAX_TERRAIN_GRID,
            max_concurrent: DEFAULT_MAX_CONCURRENT,
            session_rpm_per_ip: DEFAULT_SESSION_RPM_PER_IP,
            routing_rpm_per_ip: DEFAULT_ROUTING_RPM_PER_IP,
            routing_rpm_per_session: DEFAULT_ROUTING_RPM_PER_SESSION,
            terrain_rpm_per_ip: DEFAULT_TERRAIN_RPM_PER_IP,
            terrain_rpm_per_session: DEFAULT_TERRAIN_RPM_PER_SESSION,
        }
    }

    pub fn from_env(cookie_secure_default: bool, trust_proxy_default: bool) -> Result<Self, String> {
        let enabled = parse_bool_env("RIDGE_DEMO_ENABLED", false);
        let cookie_secure = parse_bool_env("RIDGE_DEMO_COOKIE_SECURE", cookie_secure_default);
        let trust_proxy = parse_bool_env("RIDGE_DEMO_TRUST_PROXY", trust_proxy_default);

        if !enabled {
            return Ok(Self::disabled(cookie_secure, trust_proxy));
        }

        let turnstile_site_key = required_env("RIDGE_DEMO_TURNSTILE_SITE_KEY")?;
        let turnstile_secret_key = required_env("RIDGE_DEMO_TURNSTILE_SECRET_KEY")?;
        let turnstile_verify_url = optional_env("RIDGE_DEMO_TURNSTILE_VERIFY_URL")
            .unwrap_or_else(|| DEFAULT_TURNSTILE_VERIFY_URL.to_string());
        let turnstile_expected_hostname = optional_env("RIDGE_DEMO_TURNSTILE_HOSTNAME");

        let session_secret = match optional_env("RIDGE_DEMO_SESSION_SECRET") {
            Some(raw) => {
                if raw.len() < MIN_SESSION_SECRET_LEN {
                    return Err(format!(
                        "RIDGE_DEMO_SESSION_SECRET must be at least {MIN_SESSION_SECRET_LEN} bytes"
                    ));
                }
                derive_secret_key(raw.as_bytes())
            }
            None => {
                let mut ephemeral = [0u8; 32];
                getrandom::fill(&mut ephemeral)
                    .map_err(|err| format!("Failed to generate demo HMAC key: {err}"))?;
                tracing::warn!(
                    "RIDGE_DEMO_SESSION_SECRET is unset; generated ephemeral HMAC key (demo sessions will not survive server restarts)"
                );
                ephemeral
            }
        };

        let session_ttl_secs =
            parse_u64_env("RIDGE_DEMO_SESSION_TTL_SECS", DEFAULT_SESSION_TTL_SECS).clamp(60, 86_400);
        let max_routing_distance_km = parse_f64_env(
            "RIDGE_DEMO_MAX_ROUTING_DISTANCE_KM",
            DEFAULT_MAX_ROUTING_DISTANCE_KM,
        )
        .clamp(1.0, 100.0);
        let max_terrain_span_km =
            parse_f64_env("RIDGE_DEMO_MAX_TERRAIN_SPAN_KM", DEFAULT_MAX_TERRAIN_SPAN_KM)
                .clamp(1.0, 100.0);
        let max_terrain_points =
            parse_usize_env("RIDGE_DEMO_MAX_TERRAIN_POINTS", DEFAULT_MAX_TERRAIN_POINTS)
                .clamp(10, 5_000);
        let max_terrain_grid =
            parse_usize_env("RIDGE_DEMO_MAX_TERRAIN_GRID", DEFAULT_MAX_TERRAIN_GRID).clamp(32, 320);
        let max_concurrent =
            parse_usize_env("RIDGE_DEMO_MAX_CONCURRENT", DEFAULT_MAX_CONCURRENT).clamp(1, 16);

        let session_rpm_per_ip =
            parse_u32_env("RIDGE_DEMO_SESSION_RPM_PER_IP", DEFAULT_SESSION_RPM_PER_IP)
                .clamp(1, 120);
        let routing_rpm_per_ip =
            parse_u32_env("RIDGE_DEMO_ROUTING_RPM_PER_IP", DEFAULT_ROUTING_RPM_PER_IP)
                .clamp(1, 300);
        let routing_rpm_per_session = parse_u32_env(
            "RIDGE_DEMO_ROUTING_RPM_PER_SESSION",
            DEFAULT_ROUTING_RPM_PER_SESSION,
        )
        .clamp(1, 300);
        let terrain_rpm_per_ip =
            parse_u32_env("RIDGE_DEMO_TERRAIN_RPM_PER_IP", DEFAULT_TERRAIN_RPM_PER_IP)
                .clamp(1, 120);
        let terrain_rpm_per_session = parse_u32_env(
            "RIDGE_DEMO_TERRAIN_RPM_PER_SESSION",
            DEFAULT_TERRAIN_RPM_PER_SESSION,
        )
        .clamp(1, 120);

        Ok(Self {
            enabled: true,
            turnstile_site_key: Some(turnstile_site_key),
            turnstile_secret_key: Some(turnstile_secret_key),
            turnstile_verify_url,
            turnstile_expected_hostname,
            session_secret,
            session_ttl_secs,
            cookie_secure,
            trust_proxy,
            max_routing_distance_km,
            max_terrain_span_km,
            max_terrain_points,
            max_terrain_grid,
            max_concurrent,
            session_rpm_per_ip,
            routing_rpm_per_ip,
            routing_rpm_per_session,
            terrain_rpm_per_ip,
            terrain_rpm_per_session,
        })
    }
}

pub fn derive_secret_key(raw: &[u8]) -> [u8; 32] {
    let digest = Sha256::digest(raw);
    let mut out = [0u8; 32];
    out.copy_from_slice(&digest);
    out
}

fn optional_env(key: &str) -> Option<String> {
    std::env::var(key)
        .ok()
        .map(|v| v.trim().to_string())
        .filter(|v| !v.is_empty())
}

fn required_env(key: &str) -> Result<String, String> {
    optional_env(key).ok_or_else(|| format!("{key} must be set when RIDGE_DEMO_ENABLED=true"))
}

fn parse_bool_env(key: &str, default: bool) -> bool {
    std::env::var(key)
        .ok()
        .map(|v| {
            matches!(
                v.trim().to_ascii_lowercase().as_str(),
                "1" | "true" | "yes" | "on"
            )
        })
        .unwrap_or(default)
}

fn parse_u32_env(key: &str, default: u32) -> u32 {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<u32>().ok())
        .unwrap_or(default)
}

fn parse_u64_env(key: &str, default: u64) -> u64 {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
        .unwrap_or(default)
}

fn parse_usize_env(key: &str, default: usize) -> usize {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<usize>().ok())
        .unwrap_or(default)
}

fn parse_f64_env(key: &str, default: f64) -> f64 {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<f64>().ok())
        .filter(|v| v.is_finite())
        .unwrap_or(default)
}
