use crate::{
    error::CacheError,
    model::{CachedTile, TileMeta, unix_now_secs},
};
use bytes::Bytes;
use redb::{CompactionMode, Database, ReadableDatabase, ReadableTable, TableDefinition, TableError};
use std::{
    collections::HashMap,
    path::Path,
    sync::{
        Mutex, RwLock,
        atomic::{AtomicU64, Ordering},
    },
};
use tracing::{info, warn};

const META_TABLE: TableDefinition<&str, &[u8]> = TableDefinition::new("tile_meta");
const DATA_TABLE: TableDefinition<&str, &[u8]> = TableDefinition::new("tile_data");

/// Cap redb's internal page cache to 64 MiB (default is 1 GiB) so it doesn't
/// duplicate the Moka RAM cache and bloat process memory.
const REDB_PAGE_CACHE_BYTES: usize = 64 * 1024 * 1024;

pub struct DiskTileCache {
    db: RwLock<Database>,
    max_bytes: u64,
    disk_entries: AtomicU64,
    disk_bytes: AtomicU64,
    /// In-memory LRU timestamps (unix secs) so disk eviction prioritizes
    /// keeping frequently visited regions without writing to redb on reads.
    last_accessed: Mutex<HashMap<String, u64>>,
}

impl DiskTileCache {
    pub fn open(path: impl AsRef<Path>, max_bytes: u64) -> Result<Self, CacheError> {
        let path = path.as_ref();
        if let Some(parent) = path.parent()
            && !parent.as_os_str().is_empty()
        {
            std::fs::create_dir_all(parent).map_err(|source| CacheError::Io {
                context: "create cache directory",
                source,
            })?;
        }

        let started = std::time::Instant::now();
        let db = Database::builder()
            .set_cache_size(REDB_PAGE_CACHE_BYTES)
            .set_repair_callback(|session| {
                if session.progress() == 0.0 {
                    warn!("redb recovery started");
                }
            })
            .create(path)
            .map_err(|e| CacheError::storage("open redb tile cache", e))?;
        info!(elapsed = ?started.elapsed(), "redb cache opened");

        let init_started = std::time::Instant::now();
        let (entries, bytes) = Self::init_tables_and_scan(&db)?;
        info!(
            entries,
            size_mb = format_args!("{:.1}", bytes as f64 / (1024.0 * 1024.0)),
            elapsed = ?init_started.elapsed(),
            "redb cache ready"
        );

        Ok(Self {
            db: RwLock::new(db),
            max_bytes,
            disk_entries: AtomicU64::new(entries),
            disk_bytes: AtomicU64::new(bytes),
            last_accessed: Mutex::new(HashMap::new()),
        })
    }

    pub fn touch(&self, key: &str) {
        let now = unix_now_secs();
        let mut map = self.last_accessed.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(ts) = map.get_mut(key) {
            *ts = now;
        } else {
            map.insert(key.to_string(), now);
        }
    }

    /// Reads initial entry count & byte total if tables already exist, otherwise
    /// creates both tables in a single write transaction.
    fn init_tables_and_scan(db: &Database) -> Result<(u64, u64), CacheError> {
        let read_txn = db
            .begin_read()
            .map_err(|e| CacheError::storage("begin init read txn", e))?;

        match (
            read_txn.open_table(META_TABLE),
            read_txn.open_table(DATA_TABLE),
        ) {
            (Ok(meta_table), Ok(_data_table)) => {
                let mut count = 0u64;
                let mut bytes = 0u64;
                for row in meta_table
                    .iter()
                    .map_err(|e| CacheError::storage("iterate meta table on startup", e))?
                {
                    let (_, v) = row.map_err(|e| CacheError::storage("read meta row", e))?;
                    count += 1;
                    if let Ok(meta) = serde_json::from_slice::<TileMeta>(v.value()) {
                        bytes = bytes.saturating_add(meta.size_bytes);
                    }
                }
                Ok((count, bytes))
            }
            (Err(TableError::TableDoesNotExist(_)), _)
            | (_, Err(TableError::TableDoesNotExist(_))) => {
                drop(read_txn);
                let write_txn = db
                    .begin_write()
                    .map_err(|e| CacheError::storage("begin init write txn", e))?;
                {
                    let _ = write_txn
                        .open_table(META_TABLE)
                        .map_err(|e| CacheError::storage("init meta table", e))?;
                    let _ = write_txn
                        .open_table(DATA_TABLE)
                        .map_err(|e| CacheError::storage("init data table", e))?;
                }
                write_txn
                    .commit()
                    .map_err(|e| CacheError::storage("commit init txn", e))?;
                Ok((0, 0))
            }
            (Err(e), _) => Err(CacheError::storage("open meta table", e)),
            (_, Err(e)) => Err(CacheError::storage("open data table", e)),
        }
    }

    pub fn get(&self, key: &str) -> Result<Option<CachedTile>, CacheError> {
        let db = self.db.read().unwrap_or_else(|e| e.into_inner());
        let read_txn = db
            .begin_read()
            .map_err(|e| CacheError::storage("begin read txn", e))?;

        let meta_table = read_txn
            .open_table(META_TABLE)
            .map_err(|e| CacheError::storage("open meta table", e))?;
        let Some(meta_guard) = meta_table
            .get(key)
            .map_err(|e| CacheError::storage("read meta", e))?
        else {
            return Ok(None);
        };

        let meta: TileMeta =
            serde_json::from_slice(meta_guard.value()).map_err(|source| CacheError::Codec {
                context: "decode tile metadata",
                source,
            })?;

        let data_table = read_txn
            .open_table(DATA_TABLE)
            .map_err(|e| CacheError::storage("open data table", e))?;
        let Some(data_guard) = data_table
            .get(key)
            .map_err(|e| CacheError::storage("read tile bytes", e))?
        else {
            return Ok(None);
        };

        self.touch(key);

        Ok(Some(CachedTile {
            content_type: meta.content_type,
            etag: meta.etag,
            data: Bytes::copy_from_slice(data_guard.value()),
            fetched_at: meta.fetched_at,
        }))
    }

    /// Persists a batch of tiles inside a single `redb` write transaction,
    /// amortizing fsync overhead and preventing B-tree page fragmentation.
    pub fn put_batch(&self, items: &[(String, CachedTile)]) -> Result<usize, CacheError> {
        if items.is_empty() {
            return Ok(0);
        }

        // Encode metadata outside the write transaction to minimize lock hold time.
        let mut encoded = Vec::with_capacity(items.len());
        for (key, tile) in items {
            let meta = TileMeta {
                content_type: tile.content_type.clone(),
                etag: tile.etag.clone(),
                fetched_at: tile.fetched_at,
                size_bytes: tile.data.len() as u64,
            };
            let meta_bytes = serde_json::to_vec(&meta).map_err(|source| CacheError::Codec {
                context: "encode tile metadata",
                source,
            })?;
            encoded.push((key.as_str(), meta_bytes, tile.data.as_ref(), meta.size_bytes));
        }

        let db = self.db.read().unwrap_or_else(|e| e.into_inner());
        let write_txn = db
            .begin_write()
            .map_err(|e| CacheError::storage("begin batch write txn", e))?;

        let mut added_entries: u64 = 0;
        let mut added_bytes: u64 = 0;
        let mut replaced_bytes: u64 = 0;

        {
            let mut meta_table = write_txn
                .open_table(META_TABLE)
                .map_err(|e| CacheError::storage("open meta table", e))?;
            let mut data_table = write_txn
                .open_table(DATA_TABLE)
                .map_err(|e| CacheError::storage("open data table", e))?;

            for (key, meta_bytes, data, new_size) in &encoded {
                let prev = meta_table
                    .insert(*key, meta_bytes.as_slice())
                    .map_err(|e| CacheError::storage("insert meta", e))?;
                if let Some(old_guard) = prev {
                    if let Ok(old_meta) = serde_json::from_slice::<TileMeta>(old_guard.value()) {
                        replaced_bytes = replaced_bytes.saturating_add(old_meta.size_bytes);
                    }
                } else {
                    added_entries += 1;
                }
                added_bytes = added_bytes.saturating_add(*new_size);

                data_table
                    .insert(*key, *data)
                    .map_err(|e| CacheError::storage("insert data", e))?;
            }
        }

        write_txn
            .commit()
            .map_err(|e| CacheError::storage("commit batch tile write", e))?;

        if added_entries > 0 {
            self.disk_entries.fetch_add(added_entries, Ordering::Relaxed);
        }
        let _ = self
            .disk_bytes
            .try_update(Ordering::Relaxed, Ordering::Relaxed, |cur| {
                Some(cur.saturating_add(added_bytes).saturating_sub(replaced_bytes))
            });

        {
            let now = unix_now_secs();
            let mut map = self.last_accessed.lock().unwrap_or_else(|e| e.into_inner());
            for (key, _) in items {
                map.insert(key.clone(), now);
            }
        }

        Ok(encoded.len())
    }

    /// Evicts oldest tiles down to 85% of `max_bytes` when over budget, then
    /// compacts the database file so freed pages are returned to the OS.
    pub fn evict_if_needed(&self) -> Result<usize, CacheError> {
        // O(1) fast path: avoid scanning META_TABLE unless we actually exceed budget.
        if self.disk_bytes.load(Ordering::Relaxed) <= self.max_bytes {
            return Ok(0);
        }

        let (to_remove, remaining_entries, remaining_bytes) = {
            let db = self.db.read().unwrap_or_else(|e| e.into_inner());
            let read_txn = db
                .begin_read()
                .map_err(|e| CacheError::storage("begin eviction scan", e))?;
            let meta_table = read_txn
                .open_table(META_TABLE)
                .map_err(|e| CacheError::storage("open meta table", e))?;

            let mut total_bytes: u64 = 0;
            let mut entries: Vec<(String, u64, u64)> = Vec::new();

            for row in meta_table
                .iter()
                .map_err(|e| CacheError::storage("iterate meta table", e))?
            {
                let (k, v) = row.map_err(|e| CacheError::storage("read meta row", e))?;
                if let Ok(meta) = serde_json::from_slice::<TileMeta>(v.value()) {
                    total_bytes = total_bytes.saturating_add(meta.size_bytes);
                    entries.push((k.value().to_string(), meta.fetched_at, meta.size_bytes));
                }
            }

            let total_entries = entries.len() as u64;
            if total_bytes <= self.max_bytes {
                self.disk_entries.store(total_entries, Ordering::Relaxed);
                self.disk_bytes.store(total_bytes, Ordering::Relaxed);
                return Ok(0);
            }

            let target_bytes = (self.max_bytes * 85) / 100;
            {
                let accessed = self.last_accessed.lock().unwrap_or_else(|e| e.into_inner());
                for (key, sort_ts, _) in &mut entries {
                    if let Some(&ts) = accessed.get(key.as_str())
                        && ts > *sort_ts
                    {
                        *sort_ts = ts;
                    }
                }
            }
            entries.sort_unstable_by_key(|(_, last_used, _)| *last_used);

            let mut to_remove = Vec::new();
            for (key, _, size) in entries {
                if total_bytes <= target_bytes {
                    break;
                }
                total_bytes = total_bytes.saturating_sub(size);
                to_remove.push(key);
            }

            let remaining_entries = total_entries.saturating_sub(to_remove.len() as u64);
            (to_remove, remaining_entries, total_bytes)
        };

        if to_remove.is_empty() {
            return Ok(0);
        }

        {
            let db = self.db.read().unwrap_or_else(|e| e.into_inner());
            let write_txn = db
                .begin_write()
                .map_err(|e| CacheError::storage("begin eviction txn", e))?;
            {
                let mut meta_table = write_txn
                    .open_table(META_TABLE)
                    .map_err(|e| CacheError::storage("open meta table", e))?;
                let mut data_table = write_txn
                    .open_table(DATA_TABLE)
                    .map_err(|e| CacheError::storage("open data table", e))?;

                for key in &to_remove {
                    let _ = meta_table.remove(key.as_str());
                    let _ = data_table.remove(key.as_str());
                }
            }
            write_txn
                .commit()
                .map_err(|e| CacheError::storage("commit eviction txn", e))?;
        }

        self.disk_entries.store(remaining_entries, Ordering::Relaxed);
        self.disk_bytes.store(remaining_bytes, Ordering::Relaxed);
        {
            let mut accessed = self.last_accessed.lock().unwrap_or_else(|e| e.into_inner());
            for key in &to_remove {
                accessed.remove(key);
            }
        }

        // Best-effort compaction to reclaim disk space after eviction.
        if let Ok(mut db) = self.db.try_write()
            && let Err(e) = db.compact(CompactionMode::Balanced)
        {
            warn!(error = %e, "Post-eviction redb compaction skipped");
        }

        Ok(to_remove.len())
    }

    pub fn stats(&self) -> (u64, u64) {
        (
            self.disk_entries.load(Ordering::Relaxed),
            self.disk_bytes.load(Ordering::Relaxed),
        )
    }

    pub fn clear(&self) -> Result<(), CacheError> {
        let mut db = self.db.write().unwrap_or_else(|e| e.into_inner());
        let write_txn = db
            .begin_write()
            .map_err(|e| CacheError::storage("begin clear txn", e))?;
        let _ = write_txn.delete_table(META_TABLE);
        let _ = write_txn.delete_table(DATA_TABLE);
        {
            let _ = write_txn
                .open_table(META_TABLE)
                .map_err(|e| CacheError::storage("recreate meta table", e))?;
            let _ = write_txn
                .open_table(DATA_TABLE)
                .map_err(|e| CacheError::storage("recreate data table", e))?;
        }
        write_txn
            .commit()
            .map_err(|e| CacheError::storage("commit clear txn", e))?;

        self.disk_entries.store(0, Ordering::Relaxed);
        self.disk_bytes.store(0, Ordering::Relaxed);
        self.last_accessed
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .clear();

        if let Err(e) = db.compact(CompactionMode::Balanced) {
            warn!(error = %e, "Post-clear redb compaction failed");
        }

        Ok(())
    }
}
