use crate::{disk::DiskTileCache, error::CacheError, model::CachedTile};
use std::{
    collections::HashMap,
    sync::{
        Arc,
        atomic::{AtomicU64, Ordering},
    },
    time::Duration,
};
use tokio::sync::{mpsc, oneshot};
use tracing::{debug, warn};

pub const WRITE_QUEUE_CAPACITY: usize = 2048;
const MAX_WRITE_BATCH_SIZE: usize = 64;
const BATCH_FLUSH_DELAY: Duration = Duration::from_millis(250);

pub enum PersistOp {
    Put {
        key: String,
        tile: CachedTile,
        generation: u64,
    },
    Flush(oneshot::Sender<()>),
}

pub fn enqueue_persist(
    persist_tx: &mpsc::Sender<PersistOp>,
    key: String,
    tile: CachedTile,
    generation: u64,
) {
    if let Err(err) = persist_tx.try_send(PersistOp::Put {
        key,
        tile,
        generation,
    }) {
        warn!(error = %err, "Disk write queue full; tile kept in RAM only");
    }
}

pub async fn run_disk_flusher(
    mut rx: mpsc::Receiver<PersistOp>,
    disk: Arc<DiskTileCache>,
    generation: Arc<AtomicU64>,
) {
    let mut pending: HashMap<String, CachedTile> = HashMap::with_capacity(MAX_WRITE_BATCH_SIZE);
    let mut flush_waiters: Vec<oneshot::Sender<()>> = Vec::new();

    while let Some(op) = rx.recv().await {
        let cur_gen = generation.load(Ordering::Acquire);
        match op {
            PersistOp::Put {
                key,
                tile,
                generation: item_gen,
            } => {
                if item_gen == cur_gen {
                    pending.insert(key, tile);
                }
            }
            PersistOp::Flush(tx) => {
                flush_waiters.push(tx);
            }
        }

        // Coalesce subsequent writes up to MAX_WRITE_BATCH_SIZE or BATCH_FLUSH_DELAY
        // unless an explicit Flush barrier was requested.
        if flush_waiters.is_empty() && pending.len() < MAX_WRITE_BATCH_SIZE {
            let deadline = tokio::time::Instant::now() + BATCH_FLUSH_DELAY;
            while pending.len() < MAX_WRITE_BATCH_SIZE {
                let remaining = deadline.saturating_duration_since(tokio::time::Instant::now());
                if remaining.is_zero() {
                    break;
                }
                match tokio::time::timeout(remaining, rx.recv()).await {
                    Ok(Some(PersistOp::Put {
                        key,
                        tile,
                        generation: item_gen,
                    })) => {
                        if item_gen == generation.load(Ordering::Acquire) {
                            pending.insert(key, tile);
                        }
                    }
                    Ok(Some(PersistOp::Flush(tx))) => {
                        flush_waiters.push(tx);
                        break;
                    }
                    Ok(None) | Err(_) => break,
                }
            }
        }

        // Drain any immediately ready items without waiting further.
        while pending.len() < MAX_WRITE_BATCH_SIZE {
            match rx.try_recv() {
                Ok(PersistOp::Put {
                    key,
                    tile,
                    generation: item_gen,
                }) => {
                    if item_gen == generation.load(Ordering::Acquire) {
                        pending.insert(key, tile);
                    }
                }
                Ok(PersistOp::Flush(tx)) => {
                    flush_waiters.push(tx);
                }
                Err(_) => break,
            }
        }

        // Drop batch if a clear() occurred while we were collecting it.
        if generation.load(Ordering::Acquire) != cur_gen {
            pending.clear();
        }

        if !pending.is_empty() {
            let batch: Vec<(String, CachedTile)> = pending.drain().collect();
            let disk_ref = Arc::clone(&disk);
            let res = tokio::task::spawn_blocking(move || {
                disk_ref.put_batch(&batch)?;
                let evicted = disk_ref.evict_if_needed()?;
                Ok::<_, CacheError>((batch.len(), evicted))
            })
            .await;

            match res {
                Ok(Ok((written, evicted))) => {
                    debug!(written, evicted, "Flushed tile batch to disk cache");
                }
                Ok(Err(e)) => {
                    warn!(error = %e, "Failed to flush tile batch to disk cache");
                }
                Err(e) => {
                    warn!(error = %e, "Disk flusher blocking task panicked");
                }
            }
        }

        for waiter in flush_waiters.drain(..) {
            let _ = waiter.send(());
        }
    }
}
