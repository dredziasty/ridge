use super::{PhotoStorage, StorageError, StorageFuture, validate_relative_key};
use bytes::Bytes;
use std::io::ErrorKind;
use std::path::PathBuf;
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
}

#[cfg(test)]
#[path = "local_tests.rs"]
mod tests;
