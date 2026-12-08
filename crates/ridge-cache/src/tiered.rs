use crate::{
    disk::DiskTileCache,
    error::CacheError,
    flusher::{PersistOp, WRITE_QUEUE_CAPACITY, enqueue_persist, run_disk_flusher},
    model::{CacheConfig, CacheLookup, CachePolicy, CacheStats, CacheStatus, CachedTile},
    singleflight::{DynError, InFlightGuard, InFlightMap, subscribe_or_lead},
};
use bytes::Bytes;
use moka::future::Cache;
use std::{
    collections::{HashMap, HashSet},
    future::Future,
    path::Path,
    sync::{
        Arc, Mutex,
        atomic::{AtomicU64, Ordering},
    },
};
use tokio::sync::{mpsc, oneshot};
use tracing::{debug, warn};

#[cfg(test)]
#[path = "tiered_tests.rs"]
mod tests;

pub struct TieredTileCache {
    ram: Cache<String, CachedTile>,
    disk: Arc<DiskTileCache>,
    config: CacheConfig,
    generation: Arc<AtomicU64>,
    in_flight: Arc<InFlightMap>,
    revalidating: Arc<Mutex<HashSet<String>>>,
    persist_tx: mpsc::Sender<PersistOp>,
    persist_rx: Mutex<Option<mpsc::Receiver<PersistOp>>>,
}

impl TieredTileCache {
    pub fn open(disk_path: impl AsRef<Path>, config: CacheConfig) -> Result<Self, CacheError> {
        let disk = Arc::new(DiskTileCache::open(disk_path, config.max_disk_bytes)?);

        let ram = Cache::builder()
            .max_capacity(config.max_ram_bytes)
            .weigher(|_key: &String, value: &CachedTile| -> u32 {
                value.approx_size_bytes().min(u32::MAX as usize) as u32
            })
            .build();

        let generation = Arc::new(AtomicU64::new(0));
        let (persist_tx, persist_rx) = mpsc::channel(WRITE_QUEUE_CAPACITY);

        let cache = Self {
            ram,
            disk,
            config,
            generation,
            in_flight: Arc::new(Mutex::new(HashMap::new())),
            revalidating: Arc::new(Mutex::new(HashSet::new())),
            persist_tx,
            persist_rx: Mutex::new(Some(persist_rx)),
        };

        // Start the background batch flusher immediately if a Tokio runtime is active.
        if tokio::runtime::Handle::try_current().is_ok() {
            cache.ensure_flusher_started();
        }

        Ok(cache)
    }

    pub fn config(&self) -> &CacheConfig {
        &self.config
    }

    /// Returns a lock-free snapshot of `(ram_entries, ram_bytes)` for telemetry gauges.
    pub fn ram_snapshot(&self) -> (u64, u64) {
        (self.ram.entry_count(), self.ram.weighted_size())
    }

    fn ensure_flusher_started(&self) {
        let rx = {
            let mut guard = self.persist_rx.lock().unwrap_or_else(|e| e.into_inner());
            guard.take()
        };
        if let Some(rx) = rx {
            let disk = Arc::clone(&self.disk);
            let generation = Arc::clone(&self.generation);
            tokio::spawn(run_disk_flusher(rx, disk, generation));
        }
    }

    pub async fn get_or_fetch<F, Fut, E>(&self, key: &str, fetch: F) -> Result<CacheLookup, Arc<E>>
    where
        F: FnOnce() -> Fut + Send + 'static,
        Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
        E: Send + Sync + 'static,
    {
        self.lookup(key, true, self.config.default_policy(), fetch)
            .await
    }

    pub async fn get_or_fetch_with_policy<F, Fut, E>(
        &self,
        key: &str,
        policy: CachePolicy,
        fetch: F,
    ) -> Result<CacheLookup, Arc<E>>
    where
        F: FnOnce() -> Fut + Send + 'static,
        Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
        E: Send + Sync + 'static,
    {
        self.lookup(key, true, policy, fetch).await
    }

    pub async fn get_or_fetch_foreground<F, Fut, E>(
        &self,
        key: &str,
        fetch: F,
    ) -> Result<CacheLookup, Arc<E>>
    where
        F: FnOnce() -> Fut + Send + 'static,
        Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
        E: Send + Sync + 'static,
    {
        self.lookup(key, false, self.config.default_policy(), fetch)
            .await
    }

    pub async fn get_or_fetch_foreground_with_policy<F, Fut, E>(
        &self,
        key: &str,
        policy: CachePolicy,
        fetch: F,
    ) -> Result<CacheLookup, Arc<E>>
    where
        F: FnOnce() -> Fut + Send + 'static,
        Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
        E: Send + Sync + 'static,
    {
        self.lookup(key, false, policy, fetch).await
    }

    async fn lookup<F, Fut, E>(
        &self,
        key: &str,
        refresh_stale: bool,
        policy: CachePolicy,
        fetch: F,
    ) -> Result<CacheLookup, Arc<E>>
    where
        F: FnOnce() -> Fut + Send + 'static,
        Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
        E: Send + Sync + 'static,
    {
        self.ensure_flusher_started();

        let ttl_secs = policy.ttl.as_secs();
        let max_stale_secs = (policy.ttl + policy.stale_grace).as_secs();
        let mut fetch_opt = Some(fetch);

        loop {
            // 1. Fast path: L2 RAM hit
            let mut ram_stale: Option<CachedTile> = None;
            if let Some(tile) = self.ram.get(key).await {
                let age = tile.age_secs();
                if age < ttl_secs {
                    self.disk.touch(key);
                    return Ok(CacheLookup {
                        tile,
                        status: CacheStatus::HitRam,
                    });
                }
                if age < max_stale_secs {
                    self.disk.touch(key);
                    if refresh_stale && let Some(f) = fetch_opt.take() {
                        self.spawn_revalidate(key.to_string(), f);
                    }
                    return Ok(CacheLookup {
                        tile,
                        status: CacheStatus::Stale,
                    });
                }
                ram_stale = Some(tile);
            }

            // 2. Singleflight across L3 disk + upstream fetch
            let (mut rx, leader_tx) = subscribe_or_lead(&self.in_flight, key);

            if let Some(tx) = leader_tx {
                let Some(fetch_fn) = fetch_opt.take() else {
                    continue;
                };

                let guard = InFlightGuard::new(key.to_string(), Arc::clone(&self.in_flight), tx.clone());
                let ram = self.ram.clone();
                let disk = Arc::clone(&self.disk);
                let generation = Arc::clone(&self.generation);
                let revalidating = Arc::clone(&self.revalidating);
                let persist_tx = self.persist_tx.clone();
                let key_owned = key.to_string();

                tokio::spawn(async move {
                    let gen_at_start = generation.load(Ordering::Acquire);
                    let mut stale_fallback = ram_stale;

                    if stale_fallback.is_none() {
                        let disk_read = Arc::clone(&disk);
                        let disk_key = key_owned.clone();
                        let from_disk = match tokio::task::spawn_blocking(move || {
                            disk_read.get(&disk_key)
                        })
                        .await
                        {
                            Ok(Ok(opt)) => opt,
                            Ok(Err(err)) => {
                                warn!(key = %key_owned, error = %err, "Disk tile cache read failed");
                                None
                            }
                            Err(err) => {
                                warn!(key = %key_owned, error = %err, "Disk tile cache read task failed");
                                None
                            }
                        };

                        if let Some(tile) = from_disk {
                            let age = tile.age_secs();
                            if age < ttl_secs {
                                if generation.load(Ordering::Acquire) == gen_at_start {
                                    ram.insert(key_owned, tile.clone()).await;
                                }
                                guard.publish(Ok(CacheLookup {
                                    tile,
                                    status: CacheStatus::HitDisk,
                                }));
                                return;
                            }
                            if age < max_stale_secs {
                                if generation.load(Ordering::Acquire) == gen_at_start {
                                    ram.insert(key_owned.clone(), tile.clone()).await;
                                    if refresh_stale {
                                        spawn_bg_refresh(
                                            key_owned,
                                            fetch_fn,
                                            ram,
                                            generation,
                                            revalidating,
                                            persist_tx,
                                        );
                                    }
                                }
                                guard.publish(Ok(CacheLookup {
                                    tile,
                                    status: CacheStatus::Stale,
                                }));
                                return;
                            }
                            stale_fallback = Some(tile);
                        }
                    }

                    // If all waiting callers already disconnected, skip upstream fetch.
                    if tx.receiver_count() == 0 {
                        return;
                    }

                    // True MISS or expired past grace — fetch from upstream.
                    match fetch_fn().await {
                        Ok((content_type, data)) => {
                            let tile = CachedTile::new(content_type, data);
                            if generation.load(Ordering::Acquire) == gen_at_start {
                                ram.insert(key_owned.clone(), tile.clone()).await;
                                enqueue_persist(&persist_tx, key_owned, tile.clone(), gen_at_start);
                            }
                            guard.publish(Ok(CacheLookup {
                                tile,
                                status: CacheStatus::Miss,
                            }));
                        }
                        Err(err) => {
                            if let Some(fallback) = stale_fallback {
                                warn!(
                                    key = %key_owned,
                                    "Upstream tile fetch failed; serving stale-if-error copy"
                                );
                                if generation.load(Ordering::Acquire) == gen_at_start {
                                    ram.insert(key_owned, fallback.clone()).await;
                                }
                                guard.publish(Ok(CacheLookup {
                                    tile: fallback,
                                    status: CacheStatus::Stale,
                                }));
                            } else {
                                guard.publish(Err(Arc::new(err) as DynError));
                            }
                        }
                    }
                });
            }

            let outcome = match rx.wait_for(|v| v.is_some()).await {
                Ok(val_ref) => val_ref.as_ref().cloned(),
                Err(_) => None,
            };

            match outcome {
                Some(Ok(lookup)) => return Ok(lookup),
                Some(Err(dyn_err)) => {
                    if let Ok(typed) = dyn_err.downcast::<E>() {
                        return Err(typed);
                    }
                    if let Some(fetch_fn) = fetch_opt.take() {
                        let (content_type, data) = fetch_fn().await.map_err(Arc::new)?;
                        let tile = CachedTile::new(content_type, data);
                        return Ok(CacheLookup {
                            tile,
                            status: CacheStatus::Miss,
                        });
                    }
                }
                None => continue,
            }
        }
    }

    fn spawn_revalidate<F, Fut, E>(&self, key: String, fetch: F)
    where
        F: FnOnce() -> Fut + Send + 'static,
        Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
        E: Send + Sync + 'static,
    {
        spawn_bg_refresh(
            key,
            fetch,
            self.ram.clone(),
            Arc::clone(&self.generation),
            Arc::clone(&self.revalidating),
            self.persist_tx.clone(),
        );
    }

    /// Waits for all currently queued disk writes to flush.
    pub async fn flush(&self) {
        self.ensure_flusher_started();
        let (tx, rx) = oneshot::channel();
        if self.persist_tx.send(PersistOp::Flush(tx)).await.is_ok() {
            let _ = rx.await;
        }
    }

    pub async fn stats(&self) -> Result<CacheStats, CacheError> {
        self.ram.run_pending_tasks().await;
        let ram_entries = self.ram.entry_count();
        let ram_bytes = self.ram.weighted_size();
        let (disk_entries, disk_bytes) = self.disk.stats();

        Ok(CacheStats {
            ram_entries,
            ram_bytes,
            disk_entries,
            disk_bytes,
        })
    }

    pub async fn clear(&self) -> Result<(), CacheError> {
        self.generation.fetch_add(1, Ordering::AcqRel);

        self.ram.invalidate_all();
        self.ram.run_pending_tasks().await;

        self.flush().await;

        let disk = Arc::clone(&self.disk);
        tokio::task::spawn_blocking(move || disk.clear())
            .await
            .map_err(|e| CacheError::TaskJoin(e.to_string()))??;

        Ok(())
    }
}

fn spawn_bg_refresh<F, Fut, E>(
    key: String,
    fetch: F,
    ram: Cache<String, CachedTile>,
    generation: Arc<AtomicU64>,
    revalidating: Arc<Mutex<HashSet<String>>>,
    persist_tx: mpsc::Sender<PersistOp>,
) where
    F: FnOnce() -> Fut + Send + 'static,
    Fut: Future<Output = Result<(String, Bytes), E>> + Send + 'static,
    E: Send + Sync + 'static,
{
    {
        let mut guard = revalidating.lock().unwrap_or_else(|e| e.into_inner());
        if !guard.insert(key.clone()) {
            return;
        }
    }

    let gen_at_start = generation.load(Ordering::Acquire);
    tokio::spawn(async move {
        if let Ok((content_type, data)) = fetch().await
            && generation.load(Ordering::Acquire) == gen_at_start
        {
            let fresh = CachedTile::new(content_type, data);
            ram.insert(key.clone(), fresh.clone()).await;
            enqueue_persist(&persist_tx, key.clone(), fresh, gen_at_start);
            debug!(key = %key, "Background SWR tile refresh succeeded");
        }
        revalidating
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove(&key);
    });
}
