use super::{StorageError, StorageFuture, validate_relative_key};
use sha2::{Digest, Sha256};
use std::io::ErrorKind;
use std::path::{Path, PathBuf};
use tokio::fs::{self, File};
use tokio::io::AsyncWriteExt;
use uuid::Uuid;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StagedReleaseFile {
    pub temp_path: PathBuf,
    pub size_bytes: u64,
    pub sha256: String,
}

#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct ReleaseStorageStats {
    pub location: String,
    pub exists: bool,
    pub total_files: u64,
    pub total_bytes: u64,
    pub temp_files: u64,
    pub temp_bytes: u64,
}

pub trait ReleaseTempWriter: Send {
    fn write_chunk<'a>(&'a mut self, chunk: &'a [u8]) -> StorageFuture<'a, ()>;
    fn finish(self: Box<Self>) -> StorageFuture<'static, StagedReleaseFile>;
    fn abort(self: Box<Self>) -> StorageFuture<'static, ()>;
}

pub trait ReleaseStorage: Send + Sync {
    fn begin_write<'a>(
        &'a self,
        max_bytes: u64,
    ) -> StorageFuture<'a, Box<dyn ReleaseTempWriter>>;
    fn commit<'a>(&'a self, temp_path: &'a Path, key: &'a str) -> StorageFuture<'a, ()>;
    fn discard_temp<'a>(&'a self, temp_path: &'a Path) -> StorageFuture<'a, ()>;
    fn open_read<'a>(&'a self, key: &'a str) -> StorageFuture<'a, (File, u64)>;
    fn delete<'a>(&'a self, key: &'a str) -> StorageFuture<'a, ()>;
    fn delete_prefix<'a>(&'a self, prefix: &'a str) -> StorageFuture<'a, ()>;
    fn stats<'a>(&'a self) -> StorageFuture<'a, ReleaseStorageStats>;
}

pub fn release_prefix(platform: &str, release_id: Uuid) -> String {
    format!("{platform}/{release_id}")
}

pub fn release_artifact_key(platform: &str, release_id: Uuid, abi: &str) -> String {
    format!("{platform}/{release_id}/{abi}.apk")
}

#[derive(Debug, Clone)]
pub struct LocalReleaseStorage {
    root: PathBuf,
}

impl LocalReleaseStorage {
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

    fn tmp_dir(&self) -> PathBuf {
        self.root.join(".tmp")
    }
}

struct LocalTempWriter {
    file: Option<File>,
    temp_path: PathBuf,
    hasher: Sha256,
    written_bytes: u64,
    max_bytes: u64,
    aborted: bool,
}

impl ReleaseTempWriter for LocalTempWriter {
    fn write_chunk<'a>(&'a mut self, chunk: &'a [u8]) -> StorageFuture<'a, ()> {
        Box::pin(async move {
            let next_total = self.written_bytes.saturating_add(chunk.len() as u64);
            if next_total > self.max_bytes {
                self.aborted = true;
                self.file.take();
                let _ = fs::remove_file(&self.temp_path).await;
                return Err(StorageError::TooLarge {
                    max_bytes: self.max_bytes,
                });
            }
            let file = self.file.as_mut().ok_or_else(|| {
                StorageError::Io(std::io::Error::other("temp release writer already closed"))
            })?;
            if let Err(err) = file.write_all(chunk).await {
                self.aborted = true;
                self.file.take();
                let _ = fs::remove_file(&self.temp_path).await;
                return Err(StorageError::Io(err));
            }
            self.hasher.update(chunk);
            self.written_bytes = next_total;
            Ok(())
        })
    }

    fn finish(mut self: Box<Self>) -> StorageFuture<'static, StagedReleaseFile> {
        Box::pin(async move {
            if let Some(mut file) = self.file.take() {
                if let Err(err) = file.flush().await {
                    let _ = fs::remove_file(&self.temp_path).await;
                    return Err(StorageError::Io(err));
                }
                if let Err(err) = file.sync_data().await {
                    let _ = fs::remove_file(&self.temp_path).await;
                    return Err(StorageError::Io(err));
                }
            }
            let digest = self.hasher.finalize();
            Ok(StagedReleaseFile {
                temp_path: self.temp_path,
                size_bytes: self.written_bytes,
                sha256: hex_lower(&digest),
            })
        })
    }

    fn abort(mut self: Box<Self>) -> StorageFuture<'static, ()> {
        Box::pin(async move {
            self.aborted = true;
            self.file.take();
            match fs::remove_file(&self.temp_path).await {
                Ok(()) => Ok(()),
                Err(err) if err.kind() == ErrorKind::NotFound => Ok(()),
                Err(err) => Err(StorageError::Io(err)),
            }
        })
    }
}

impl ReleaseStorage for LocalReleaseStorage {
    fn begin_write<'a>(
        &'a self,
        max_bytes: u64,
    ) -> StorageFuture<'a, Box<dyn ReleaseTempWriter>> {
        Box::pin(async move {
            let tmp_dir = self.tmp_dir();
            fs::create_dir_all(&tmp_dir).await?;
            let temp_path = tmp_dir.join(format!("upload-{}.part", Uuid::now_v7()));
            let file = File::create(&temp_path).await?;
            let writer: Box<dyn ReleaseTempWriter> = Box::new(LocalTempWriter {
                file: Some(file),
                temp_path,
                hasher: Sha256::new(),
                written_bytes: 0,
                max_bytes,
                aborted: false,
            });
            Ok(writer)
        })
    }

    fn commit<'a>(&'a self, temp_path: &'a Path, key: &'a str) -> StorageFuture<'a, ()> {
        Box::pin(async move {
            let dest = self.resolve_key(key)?;
            let parent = dest
                .parent()
                .ok_or_else(|| StorageError::InvalidKey(key.to_string()))?;
            fs::create_dir_all(parent).await?;
            fs::rename(temp_path, &dest).await?;
            Ok(())
        })
    }

    fn discard_temp<'a>(&'a self, temp_path: &'a Path) -> StorageFuture<'a, ()> {
        Box::pin(async move {
            match fs::remove_file(temp_path).await {
                Ok(()) => Ok(()),
                Err(err) if err.kind() == ErrorKind::NotFound => Ok(()),
                Err(err) => Err(StorageError::Io(err)),
            }
        })
    }

    fn open_read<'a>(&'a self, key: &'a str) -> StorageFuture<'a, (File, u64)> {
        Box::pin(async move {
            let path = self.resolve_key(key)?;
            let file = match File::open(&path).await {
                Ok(f) => f,
                Err(err) if err.kind() == ErrorKind::NotFound => return Err(StorageError::NotFound),
                Err(err) => return Err(StorageError::Io(err)),
            };
            let len = file.metadata().await?.len();
            Ok((file, len))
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

    fn stats<'a>(&'a self) -> StorageFuture<'a, ReleaseStorageStats> {
        let root = self.root.clone();
        Box::pin(async move {
            tokio::task::spawn_blocking(move || scan_release_stats(&root))
                .await
                .map_err(|err| StorageError::Io(std::io::Error::other(err)))?
        })
    }
}

fn scan_release_stats(root: &Path) -> Result<ReleaseStorageStats, StorageError> {
    let mut stats = ReleaseStorageStats {
        location: root.display().to_string(),
        exists: false,
        ..Default::default()
    };

    let entries = match std::fs::read_dir(root) {
        Ok(e) => e,
        Err(err) if err.kind() == ErrorKind::NotFound => return Ok(stats),
        Err(err) => return Err(StorageError::Io(err)),
    };
    stats.exists = true;

    let mut stack: Vec<(PathBuf, bool)> = Vec::new();
    for entry_res in entries {
        let Ok(entry) = entry_res else { continue };
        let Ok(ft) = entry.file_type() else { continue };
        if ft.is_symlink() {
            continue;
        }
        let is_tmp = entry.file_name().to_string_lossy().starts_with('.');
        if ft.is_dir() {
            stack.push((entry.path(), is_tmp));
        } else if ft.is_file() {
            record_release_file(&mut stats, &entry, is_tmp);
        }
    }

    while let Some((dir, in_tmp)) = stack.pop() {
        let Ok(children) = std::fs::read_dir(&dir) else {
            continue;
        };
        for entry_res in children {
            let Ok(entry) = entry_res else { continue };
            let Ok(ft) = entry.file_type() else { continue };
            if ft.is_symlink() {
                continue;
            }
            let is_tmp = in_tmp || entry.file_name().to_string_lossy().starts_with('.');
            if ft.is_dir() {
                stack.push((entry.path(), is_tmp));
            } else if ft.is_file() {
                record_release_file(&mut stats, &entry, is_tmp);
            }
        }
    }

    Ok(stats)
}

fn record_release_file(stats: &mut ReleaseStorageStats, entry: &std::fs::DirEntry, is_tmp: bool) {
    let Ok(meta) = entry.metadata() else { return };
    let len = meta.len();
    stats.total_files = stats.total_files.saturating_add(1);
    stats.total_bytes = stats.total_bytes.saturating_add(len);
    if is_tmp {
        stats.temp_files = stats.temp_files.saturating_add(1);
        stats.temp_bytes = stats.temp_bytes.saturating_add(len);
    }
}

fn hex_lower(bytes: &[u8]) -> String {
    const HEX: &[u8; 16] = b"0123456789abcdef";
    let mut out = String::with_capacity(bytes.len() * 2);
    for &b in bytes {
        out.push(HEX[(b >> 4) as usize] as char);
        out.push(HEX[(b & 0x0f) as usize] as char);
    }
    out
}

#[cfg(test)]
#[path = "releases_tests.rs"]
mod tests;
