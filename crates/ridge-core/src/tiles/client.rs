use super::models::{DEM_URL, HIKING_OVERLAY_URL, MTB_OVERLAY_URL};
use crate::error::RidgeError;
use std::{
    collections::HashMap,
    sync::{Arc, Mutex, RwLock},
    time::Duration,
};
use tokio::sync::Semaphore;
use tracing::{debug, error, warn};

const MAX_ATTEMPTS: usize = 3;
const REQUEST_TIMEOUT: Duration = Duration::from_secs(10);
const DEFAULT_HOST_CONCURRENCY: usize = 6;
const CDN_HOST_CONCURRENCY: usize = 10;

pub struct TileData {
    pub content_type: String,
    pub data: bytes::Bytes,
}

fn is_retryable_status(status: u16) -> bool {
    matches!(status, 408 | 429 | 500 | 502 | 503 | 504)
}

fn is_invalid_tile_content_type(content_type: &str) -> bool {
    let media_type = content_type
        .split(';')
        .next()
        .unwrap_or("")
        .trim()
        .to_ascii_lowercase();
    media_type.starts_with("text/")
        || media_type == "application/json"
        || media_type == "application/xml"
        || media_type == "application/xhtml+xml"
}

fn host_concurrency_limit(host: &str) -> usize {
    if host.ends_with(".amazonaws.com") || host == "server.arcgisonline.com" {
        CDN_HOST_CONCURRENCY
    } else {
        DEFAULT_HOST_CONCURRENCY
    }
}

fn retry_delay(attempt: usize, retry_after_header: Option<&str>) -> Duration {
    if let Some(secs) = retry_after_header.and_then(|v| v.trim().parse::<u64>().ok()) {
        return Duration::from_secs(secs.clamp(1, 2));
    }
    match attempt {
        0 => Duration::from_millis(250),
        _ => Duration::from_millis(700),
    }
}

pub struct TileHttpClient {
    http: reqwest::Client,
    allowed_hosts: RwLock<Vec<String>>,
    host_semaphores: Mutex<HashMap<String, Arc<Semaphore>>>,
}

impl TileHttpClient {
    pub fn new(http: reqwest::Client) -> Self {
        Self {
            http,
            allowed_hosts: RwLock::new(Vec::new()),
            host_semaphores: Mutex::new(HashMap::new()),
        }
    }

    pub fn is_allowed_url(&self, raw: &str) -> bool {
        let Ok(parsed) = reqwest::Url::parse(raw) else {
            return false;
        };
        if parsed.scheme() != "https" {
            return false;
        }
        let hosts = self
            .allowed_hosts
            .read()
            .unwrap_or_else(|e| e.into_inner());
        parsed
            .host_str()
            .map(|h| {
                hosts
                    .iter()
                    .any(|allowed| h == allowed || h.ends_with(&format!(".{allowed}")))
            })
            .unwrap_or(false)
    }

    pub fn set_allowed_hosts_from_urls(&self, provider_urls: impl IntoIterator<Item = String>) {
        let mut urls: Vec<String> = provider_urls.into_iter().collect();
        urls.extend([
            DEM_URL.to_string(),
            HIKING_OVERLAY_URL.to_string(),
            MTB_OVERLAY_URL.to_string(),
        ]);

        let mut hosts: Vec<String> = urls
            .into_iter()
            .filter_map(|u| reqwest::Url::parse(&u).ok())
            .filter_map(|u| u.host_str().map(str::to_string))
            .collect();

        hosts.sort();
        hosts.dedup();
        *self
            .allowed_hosts
            .write()
            .unwrap_or_else(|e| e.into_inner()) = hosts;
    }

    fn host_semaphore(&self, host: &str) -> Arc<Semaphore> {
        let mut map = self
            .host_semaphores
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        if let Some(sem) = map.get(host) {
            return Arc::clone(sem);
        }
        let sem = Arc::new(Semaphore::new(host_concurrency_limit(host)));
        map.insert(host.to_string(), Arc::clone(&sem));
        sem
    }

    pub async fn get_tile(&self, url: &str) -> Result<TileData, RidgeError> {
        if !self.is_allowed_url(url) {
            warn!(url = %url, "Blocked domain in get_tile");
            return Err(RidgeError::Forbidden("Domain not allowed".into()));
        }

        let host = reqwest::Url::parse(url)
            .ok()
            .and_then(|u| u.host_str().map(str::to_string))
            .ok_or_else(|| RidgeError::InvalidInput("Invalid tile URL".into()))?;
        let sem = self.host_semaphore(&host);

        for attempt in 0..MAX_ATTEMPTS {
            let permit = sem
                .clone()
                .acquire_owned()
                .await
                .map_err(|_| RidgeError::Internal("Upstream semaphore closed".into()))?;

            let response_result = self.http.get(url).timeout(REQUEST_TIMEOUT).send().await;

            match response_result {
                Ok(resp) => {
                    let status = resp.status();
                    if !status.is_success() {
                        let code = status.as_u16();
                        let retry_after = resp
                            .headers()
                            .get(reqwest::header::RETRY_AFTER)
                            .and_then(|v| v.to_str().ok())
                            .map(str::to_string);
                        drop(permit);

                        if is_retryable_status(code) && attempt + 1 < MAX_ATTEMPTS {
                            let delay = retry_delay(attempt, retry_after.as_deref());
                            debug!(
                                url = %url,
                                status = code,
                                attempt = attempt + 1,
                                delay_ms = delay.as_millis() as u64,
                                "Transient upstream tile error; retrying"
                            );
                            tokio::time::sleep(delay).await;
                            continue;
                        }

                        return Err(RidgeError::Upstream {
                            status: code,
                            message: "Provider returned an error".into(),
                        });
                    }

                    let content_type = resp
                        .headers()
                        .get(reqwest::header::CONTENT_TYPE)
                        .and_then(|v| v.to_str().ok())
                        .unwrap_or("application/octet-stream")
                        .to_string();

                    if is_invalid_tile_content_type(&content_type) {
                        drop(permit);
                        warn!(
                            url = %url,
                            content_type = %content_type,
                            "Upstream returned non-tile content type with 200 OK"
                        );
                        return Err(RidgeError::Upstream {
                            status: 502,
                            message: format!("Unexpected tile content-type: {content_type}"),
                        });
                    }

                    let bytes_result = resp.bytes().await;
                    drop(permit);

                    match bytes_result {
                        Ok(data) if data.is_empty() => {
                            if attempt + 1 < MAX_ATTEMPTS {
                                tokio::time::sleep(retry_delay(attempt, None)).await;
                                continue;
                            }
                            return Err(RidgeError::Upstream {
                                status: 502,
                                message: "Provider returned empty tile body".into(),
                            });
                        }
                        Ok(data) => return Ok(TileData { content_type, data }),
                        Err(e) => {
                            if attempt + 1 < MAX_ATTEMPTS {
                                debug!(
                                    url = %url,
                                    error = %e,
                                    attempt = attempt + 1,
                                    "Failed reading tile body; retrying"
                                );
                                tokio::time::sleep(retry_delay(attempt, None)).await;
                                continue;
                            }
                            error!(url = %url, error = %e, "Failed to read tile body");
                            return Err(RidgeError::Http(e));
                        }
                    }
                }
                Err(e) => {
                    drop(permit);
                    if attempt + 1 < MAX_ATTEMPTS {
                        let delay = retry_delay(attempt, None);
                        debug!(
                            url = %url,
                            error = %e,
                            attempt = attempt + 1,
                            delay_ms = delay.as_millis() as u64,
                            "Upstream tile request failed; retrying"
                        );
                        tokio::time::sleep(delay).await;
                        continue;
                    }
                    error!(url = %url, error = %e, "Failed to fetch tile");
                    return Err(RidgeError::Http(e));
                }
            }
        }

        Err(RidgeError::Internal("Tile fetch retries exhausted".into()))
    }
}
