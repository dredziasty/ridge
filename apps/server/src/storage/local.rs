use super::{PhotoStorage, StorageError, StorageFuture, StorageUsageStats, validate_relative_key};
use bytes::Bytes;
use std::io::ErrorKind;
use std::path::{Path, PathBuf};
use tokio::fs;
use uuid::Uuid;

#[derive(Debug, Clone)]
pub struct LocalPhotoStorage {
    root: PathBuf,
}

impl LocalPhotoStorage {
    pub fn new(root: impl Into<PathBuf>) -> Self {
        Self { root: root.into() }
    }

    fn resolve_key(&self, key: &str) -> Result<PathBuf, StorageError> {
        validate_relative_key(key)?;
        let mut path = self.root.clone();
        for segment in key.split('/') {
            path.push(segment);
        }
        Ok(path)
    }
}

impl PhotoStorage for LocalPhotoStorage {
    fn put<'a>(&'a self, key: &'a str, data: Bytes) -> StorageFuture<'a, ()> {
        Box::pin(async move {
            let dest = self.resolve_key(key)?;
            let parent = dest
                .parent()
                .ok_or_else(|| StorageError::InvalidKey(key.to_string()))?;
            fs::create_dir_all(parent).await?;

            let tmp_name = format!(".tmp-{}", Uuid::now_v7());
            let tmp_path = parent.join(tmp_name);
            if let Err(err) = fs::write(&tmp_path, &data).await {
                let _ = fs::remove_file(&tmp_path).await;
                return Err(StorageError::Io(err));
            }
            if let Err(err) = fs::rename(&tmp_path, &dest).await {
                let _ = fs::remove_file(&tmp_path).await;
                return Err(StorageError::Io(err));
            }
            Ok(())
        })
    }

    fn get<'a>(&'a self, key: &'a str) -> StorageFuture<'a, Bytes> {
        Box::pin(async move {
            let path = self.resolve_key(key)?;
            match fs::read(&path).await {
                Ok(bytes) => Ok(Bytes::from(bytes)),
                Err(err) if err.kind() == ErrorKind::NotFound => Err(StorageError::NotFound),
                Err(err) => Err(StorageError::Io(err)),
            }
        })
    }

    fn delete<'a>(&'a self, key: &'a str) -> StorageFuture<'a, ()> {
        Box::pin(async move {
            let path = self.resolve_key(key)?;
            match fs::remove_file(&path).await {
                Ok(()) => Ok(()),
                Err(err) if err.kind() == ErrorKind::NotFound => Ok(()),
                Err(err) => Err(StorageError::Io(err)),
            }
        })
    }

    fn delete_prefix<'a>(&'a self, prefix: &'a str) -> StorageFuture<'a, ()> {
        Box::pin(async move {
            let path = self.resolve_key(prefix)?;
            match fs::remove_dir_all(&path).await {
                Ok(()) => Ok(()),
                Err(err) if err.kind() == ErrorKind::NotFound => Ok(()),
                Err(err) => Err(StorageError::Io(err)),
            }
        })
    }

    fn stats<'a>(&'a self) -> StorageFuture<'a, StorageUsageStats> {
        let root = self.root.clone();
        Box::pin(async move {
            tokio::task::spawn_blocking(move || scan_directory_stats(&root))
                .await
                .map_err(|err| StorageError::Io(std::io::Error::other(err)))?
        })
    }
}

fn scan_directory_stats(root: &Path) -> Result<StorageUsageStats, StorageError> {
    let mut stats = StorageUsageStats {
        location: root.display().to_string(),
        exists: false,
        ..Default::default()
    };

    let root_entries = match std::fs::read_dir(root) {
        Ok(entries) => entries,
        Err(err) if err.kind() == ErrorKind::NotFound => return Ok(stats),
        Err(err) => return Err(StorageError::Io(err)),
    };

    stats.exists = true;
    let mut stack: Vec<PathBuf> = Vec::new();

    for entry_res in root_entries {
        let entry = match entry_res {
            Ok(e) => e,
            Err(err) if err.kind() == ErrorKind::NotFound => continue,
            Err(err) => return Err(StorageError::Io(err)),
        };
        let file_type = match entry.file_type() {
            Ok(ft) => ft,
            Err(err) if err.kind() == ErrorKind::NotFound => continue,
            Err(err) => return Err(StorageError::Io(err)),
        };
        if file_type.is_symlink() {
            continue;
        }
        if file_type.is_dir() {
            stats.route_dirs = stats.route_dirs.saturating_add(1);
            stack.push(entry.path());
        } else if file_type.is_file() {
            record_file(&mut stats, &entry)?;
        }
    }

    while let Some(dir) = stack.pop() {
        let entries = match std::fs::read_dir(&dir) {
            Ok(e) => e,
            Err(err) if err.kind() == ErrorKind::NotFound => continue,
            Err(err) => return Err(StorageError::Io(err)),
        };
        for entry_res in entries {
            let entry = match entry_res {
                Ok(e) => e,
                Err(err) if err.kind() == ErrorKind::NotFound => continue,
                Err(err) => return Err(StorageError::Io(err)),
            };
            let file_type = match entry.file_type() {
                Ok(ft) => ft,
                Err(err) if err.kind() == ErrorKind::NotFound => continue,
                Err(err) => return Err(StorageError::Io(err)),
            };
            if file_type.is_symlink() {
                continue;
            }
            if file_type.is_dir() {
                stack.push(entry.path());
            } else if file_type.is_file() {
                record_file(&mut stats, &entry)?;
            }
        }
    }

    Ok(stats)
}

fn record_file(stats: &mut StorageUsageStats, entry: &std::fs::DirEntry) -> Result<(), StorageError> {
    let meta = match entry.metadata() {
        Ok(m) => m,
        Err(err) if err.kind() == ErrorKind::NotFound => return Ok(()),
        Err(err) => return Err(StorageError::Io(err)),
    };
    let len = meta.len();
    stats.total_files = stats.total_files.saturating_add(1);
    stats.total_bytes = stats.total_bytes.saturating_add(len);

    let name = entry.file_name();
    let name_str = name.to_string_lossy();
    if name_str.starts_with(".tmp-") {
        stats.temp.record(len);
    } else if name_str.ends_with("_thumb.webp") {
        stats.thumbnails.record(len);
    } else if !name_str.starts_with('.') && name_str.contains("_orig.") {
        stats.originals.record(len);
    } else if name_str.ends_with(".webp") {
        stats.display.record(len);
    } else {
        stats.other.record(len);
    }
    Ok(())
}

#[cfg(test)]
#[path = "local_tests.rs"]
mod tests;
