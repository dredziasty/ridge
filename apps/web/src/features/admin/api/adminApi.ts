import { apiFetch, apiJson, assertApiOk } from "@/shared/api/apiClient";
import type { BasemapProvider } from "@/shared/geo/mapTypes";
import type {
  PhotoStorageBucket,
  PhotoStorageStats,
} from "../model/photoStorageStats";

export type { PhotoStorageBucket, PhotoStorageStats };

export interface CacheStats {
  ram_entries: number;
  ram_bytes: number;
  disk_entries: number;
  disk_bytes: number;
}

export interface DbTableStat {
  name: string;
  total_bytes: number;
  table_bytes: number;
  index_bytes: number;
  row_estimate: number;
}

export interface DbStats {
  database_name: string;
  total_bytes: number;
  tables_bytes: number;
  indexes_bytes: number;
  total_rows_estimate: number;
  tables: DbTableStat[];
}

export interface AdminUser {
  id: string;
  username: string;
  display_name: string;
  role: "admin" | "user" | string;
  is_active: boolean;
  route_count: number;
  active_sessions: number;
  created_at: string;
  last_login_at: string | null;
}

export type CreateProviderPayload = Omit<BasemapProvider, "enabled">;

export type UpdateProviderPayload = Omit<BasemapProvider, "id" | "enabled"> & {
  enabled?: boolean;
};

interface CacheStatsDto {
  ram_entries: number;
  ram_bytes: number;
  disk_entries: number;
  disk_bytes: number;
}

interface DbTableStatDto {
  name: string;
  total_bytes: number;
  table_bytes: number;
  index_bytes: number;
  row_estimate: number;
}

interface DbStatsDto {
  database_name: string;
  total_bytes: number;
  tables_bytes: number;
  indexes_bytes: number;
  total_rows_estimate: number;
  tables: DbTableStatDto[];
}

interface AdminUserDto {
  id: string;
  username: string;
  display_name: string;
  role: string;
  is_active: boolean;
  route_count: number;
  active_sessions: number;
  created_at: string;
  last_login_at?: string | null;
}

interface PhotoStorageBucketDto {
  files: number;
  bytes: number;
}

interface PhotoStorageStatsDto {
  storage_dir: string;
  dir_exists: boolean;
  store_original: boolean;
  total_bytes: number;
  total_files: number;
  route_dirs: number;
  originals: PhotoStorageBucketDto;
  display: PhotoStorageBucketDto;
  thumbnails: PhotoStorageBucketDto;
  temp: PhotoStorageBucketDto;
  other: PhotoStorageBucketDto;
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

function mapCacheStatsFromDto(dto: CacheStatsDto): CacheStats {
  return {
    ram_entries: dto.ram_entries,
    ram_bytes: dto.ram_bytes,
    disk_entries: dto.disk_entries,
    disk_bytes: dto.disk_bytes,
  };
}

function mapDbStatsFromDto(dto: DbStatsDto): DbStats {
  return {
    database_name: dto.database_name,
    total_bytes: dto.total_bytes,
    tables_bytes: dto.tables_bytes,
    indexes_bytes: dto.indexes_bytes,
    total_rows_estimate: dto.total_rows_estimate,
    tables: dto.tables.map((t) => ({
      name: t.name,
      total_bytes: t.total_bytes,
      table_bytes: t.table_bytes,
      index_bytes: t.index_bytes,
      row_estimate: t.row_estimate,
    })),
  };
}

function mapAdminUserFromDto(dto: AdminUserDto): AdminUser {
  return {
    id: dto.id,
    username: dto.username,
    display_name: dto.display_name,
    role: dto.role,
    is_active: Boolean(dto.is_active),
    route_count: dto.route_count,
    active_sessions: dto.active_sessions,
    created_at: dto.created_at,
    last_login_at: dto.last_login_at ?? null,
  };
}

function mapPhotoBucketFromDto(dto: PhotoStorageBucketDto): PhotoStorageBucket {
  return {
    files: dto.files,
    bytes: dto.bytes,
  };
}

function mapPhotoStorageStatsFromDto(
  dto: PhotoStorageStatsDto,
): PhotoStorageStats {
  return {
    storage_dir: dto.storage_dir,
    dir_exists: Boolean(dto.dir_exists),
    store_original: Boolean(dto.store_original),
    total_bytes: dto.total_bytes,
    total_files: dto.total_files,
    route_dirs: dto.route_dirs,
    originals: mapPhotoBucketFromDto(dto.originals),
    display: mapPhotoBucketFromDto(dto.display),
    thumbnails: mapPhotoBucketFromDto(dto.thumbnails),
    temp: mapPhotoBucketFromDto(dto.temp),
    other: mapPhotoBucketFromDto(dto.other),
    total_photos: dto.total_photos,
    routes_with_photos: dto.routes_with_photos,
    ready_photos: dto.ready_photos,
    pending_photos: dto.pending_photos,
    processing_photos: dto.processing_photos,
    failed_photos: dto.failed_photos,
    originals_in_db: dto.originals_in_db,
    tracked_files: dto.tracked_files,
    tracked_bytes: dto.tracked_bytes,
  };
}

export async function fetchTileCacheStats(): Promise<CacheStats> {
  const dto = await apiJson<CacheStatsDto>("/tiles/cache");
  return mapCacheStatsFromDto(dto);
}

export async function clearServerTileCache(): Promise<void> {
  await assertApiOk(await apiFetch("/tiles/cache", { method: "DELETE" }));
}

export async function fetchAdminDbStats(): Promise<DbStats> {
  const dto = await apiJson<DbStatsDto>("/admin/db-stats");
  return mapDbStatsFromDto(dto);
}

export async function fetchAdminPhotoStats(): Promise<PhotoStorageStats> {
  const dto = await apiJson<PhotoStorageStatsDto>("/admin/photo-stats");
  return mapPhotoStorageStatsFromDto(dto);
}

export async function listAdminUsers(): Promise<AdminUser[]> {
  const dtos = await apiJson<AdminUserDto[]>("/admin/users");
  return dtos.map(mapAdminUserFromDto);
}

export async function setAdminUserActive(
  userId: string,
  isActive: boolean,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/admin/users/${encodeURIComponent(userId)}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ is_active: isActive }),
    }),
  );
}

export async function revokeAdminUserSessions(userId: string): Promise<void> {
  await assertApiOk(
    await apiFetch(
      `/admin/users/${encodeURIComponent(userId)}/revoke-sessions`,
      { method: "POST" },
    ),
  );
}

export async function createTileProvider(
  payload: CreateProviderPayload,
): Promise<void> {
  await assertApiOk(
    await apiFetch("/tiles/providers", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    }),
  );
}

export async function updateTileProvider(
  id: string,
  payload: UpdateProviderPayload,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/tiles/providers/${encodeURIComponent(id)}`, {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    }),
  );
}

export async function toggleTileProvider(
  id: string,
  enabled: boolean,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/tiles/providers/${encodeURIComponent(id)}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ enabled }),
    }),
  );
}

export async function deleteTileProvider(id: string): Promise<void> {
  await assertApiOk(
    await apiFetch(`/tiles/providers/${encodeURIComponent(id)}`, {
      method: "DELETE",
    }),
  );
}
