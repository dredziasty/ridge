export type AdminSectionId = "users" | "providers" | "mobile" | "storage";

export interface PhotoStorageBucket {
  files: number;
  bytes: number;
}

export interface PhotoStorageStats {
  storage_dir: string;
  dir_exists: boolean;
  store_original: boolean;
  total_bytes: number;
  total_files: number;
  route_dirs: number;
  originals: PhotoStorageBucket;
  display: PhotoStorageBucket;
  thumbnails: PhotoStorageBucket;
  temp: PhotoStorageBucket;
  other: PhotoStorageBucket;
  total_photos: number;
  routes_with_photos: number;
  ready_photos: number;
  pending_photos: number;
  processing_photos: number;
  failed_photos: number;
  originals_in_db: number;
  tracked_files: number;
  tracked_bytes: number;
}
