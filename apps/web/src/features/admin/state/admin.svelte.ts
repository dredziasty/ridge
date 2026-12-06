import {
  clearServerTileCache,
  createTileProvider,
  deleteTileProvider,
  fetchAdminDbStats,
  fetchAdminPhotoStats,
  fetchTileCacheStats,
  listAdminUsers,
  revokeAdminUserSessions,
  setAdminUserActive,
  toggleTileProvider,
  updateTileProvider,
  type AdminUser,
  type CacheStats,
  type CreateProviderPayload,
  type DbStats,
  type DbTableStat,
  type PhotoStorageBucket,
  type PhotoStorageStats,
  type UpdateProviderPayload,
} from "../api/adminApi";
import {
  LEGACY_TILE_SW_CACHE_NAMES,
  TILE_SW_CACHE_NAME,
} from "@/shared/api/apiClient";
import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import { mapState } from "@/features/map/state/map.svelte";

export type {
  AdminUser,
  CacheStats,
  CreateProviderPayload,
  DbStats,
  DbTableStat,
  PhotoStorageBucket,
  PhotoStorageStats,
  UpdateProviderPayload,
};

const PHOTO_STATS_WS_DEBOUNCE_MS = 400;
const ADMIN_FAST_WS_DEBOUNCE_MS = 300;
const DB_STATS_WS_DEBOUNCE_MS = 1500;

class AdminState {
  cacheStats = $state<CacheStats | null>(null);
  dbStats = $state<DbStats | null>(null);
  dbStatsLoading = $state(false);
  dbStatsError = $state<string | null>(null);

  photoStats = $state<PhotoStorageStats | null>(null);
  photoStatsLoading = $state(false);
  photoStatsError = $state<string | null>(null);

  users = $state<AdminUser[]>([]);
  usersLoading = $state(false);
  usersError = $state<string | null>(null);

  private photoStatsGeneration = 0;
  private dbStatsGeneration = 0;
  private usersGeneration = 0;

  reset() {
    this.photoStatsGeneration += 1;
    this.dbStatsGeneration += 1;
    this.usersGeneration += 1;
    this.cacheStats = null;
    this.dbStats = null;
    this.dbStatsLoading = false;
    this.dbStatsError = null;
    this.photoStats = null;
    this.photoStatsLoading = false;
    this.photoStatsError = null;
    this.users = [];
    this.usersLoading = false;
    this.usersError = null;
  }

  async loadCacheStats() {
    try {
      this.cacheStats = await fetchTileCacheStats();
    } catch (err) {
      console.error("Błąd pobierania statystyk cache:", err);
    }
  }

  async loadDbStats(silent = false) {
    const gen = ++this.dbStatsGeneration;
    if (!silent || !this.dbStats) {
      this.dbStatsLoading = true;
      this.dbStatsError = null;
    }
    try {
      const next = await fetchAdminDbStats();
      if (this.dbStatsGeneration !== gen) return;
      this.dbStats = next;
      this.dbStatsError = null;
    } catch (err) {
      if (this.dbStatsGeneration !== gen) return;
      console.error("Błąd pobierania statystyk PostgreSQL:", err);
      if (!silent || !this.dbStats) {
        this.dbStatsError =
          err instanceof Error ? err.message : "Błąd pobierania statystyk";
      }
    } finally {
      if (this.dbStatsGeneration === gen) {
        this.dbStatsLoading = false;
      }
    }
  }

  async loadPhotoStats(silent = false) {
    const gen = ++this.photoStatsGeneration;
    if (!silent || !this.photoStats) {
      this.photoStatsLoading = true;
      this.photoStatsError = null;
    }

    try {
      const next = await fetchAdminPhotoStats();
      if (this.photoStatsGeneration !== gen) return;
      this.photoStats = next;
      this.photoStatsError = null;
    } catch (err) {
      if (this.photoStatsGeneration !== gen) return;
      console.error("Błąd pobierania statystyk zdjęć:", err);
      if (!silent || !this.photoStats) {
        this.photoStatsError =
          err instanceof Error ? err.message : "Błąd pobierania statystyk";
      }
    } finally {
      if (this.photoStatsGeneration === gen) {
        this.photoStatsLoading = false;
      }
    }
  }

  subscribeAdminLive(): () => void {
    const timers = new Map<string, ReturnType<typeof setTimeout>>();

    const schedule = (key: string, delayMs: number, fn: () => void) => {
      const existing = timers.get(key);
      if (existing !== undefined) clearTimeout(existing);
      timers.set(
        key,
        setTimeout(() => {
          timers.delete(key);
          fn();
        }, delayMs),
      );
    };

    const clearAll = () => {
      for (const timer of timers.values()) clearTimeout(timer);
      timers.clear();
    };

    const unsubscribe = subscribeRealtime((frame: RealtimeFrame) => {
      if (frame.type === "photo_storage_changed") {
        schedule("photos", PHOTO_STATS_WS_DEBOUNCE_MS, () => {
          void this.loadPhotoStats(true);
        });
        return;
      }
      if (frame.type === "admin_users_changed") {
        schedule("users", ADMIN_FAST_WS_DEBOUNCE_MS, () => {
          void this.loadUsers(true);
        });
        return;
      }
      if (frame.type === "tile_cache_changed") {
        schedule("cache", ADMIN_FAST_WS_DEBOUNCE_MS, () => {
          void this.loadCacheStats();
        });
        return;
      }
      if (frame.type === "db_stats_changed") {
        schedule("db", DB_STATS_WS_DEBOUNCE_MS, () => {
          void this.loadDbStats(true);
        });
        return;
      }
      if (frame.type === "reconnected" || frame.type === "resync") {
        clearAll();
        void this.loadPhotoStats(true);
        void this.loadUsers(true);
        void this.loadCacheStats();
        void this.loadDbStats(true);
      }
    });

    return () => {
      unsubscribe();
      clearAll();
    };
  }

  async loadUsers(silent = false) {
    const gen = ++this.usersGeneration;
    if (!silent || this.users.length === 0) {
      this.usersLoading = true;
      this.usersError = null;
    }
    try {
      const next = await listAdminUsers();
      if (this.usersGeneration !== gen) return;
      this.users = next;
      this.usersError = null;
    } catch (err) {
      if (this.usersGeneration !== gen) return;
      console.error("Błąd pobierania listy użytkowników:", err);
      if (!silent || this.users.length === 0) {
        this.usersError =
          err instanceof Error ? err.message : "Błąd pobierania użytkowników";
      }
    } finally {
      if (this.usersGeneration === gen) {
        this.usersLoading = false;
      }
    }
  }

  async setUserActive(userId: string, isActive: boolean) {
    await setAdminUserActive(userId, isActive);
    await this.loadUsers();
  }

  async revokeUserSessions(userId: string) {
    await revokeAdminUserSessions(userId);
    await this.loadUsers();
  }

  async clearTileCache() {
    await clearServerTileCache();

    if ("serviceWorker" in navigator) {
      navigator.serviceWorker.controller?.postMessage({
        type: "CLEAR_TILE_CACHE",
      });
    }
    if ("caches" in window) {
      await caches.delete(TILE_SW_CACHE_NAME).catch(() => {});
      for (const legacyName of LEGACY_TILE_SW_CACHE_NAMES) {
        await caches.delete(legacyName).catch(() => {});
      }
    }

    await this.loadCacheStats();
  }

  async addProvider(payload: CreateProviderPayload) {
    await createTileProvider(payload);
    await mapState.loadMapConfig();
  }

  async updateProvider(id: string, payload: UpdateProviderPayload) {
    await updateTileProvider(id, payload);
    await mapState.loadMapConfig();
  }

  async toggleProvider(id: string, enabled: boolean) {
    await toggleTileProvider(id, enabled);
    await mapState.loadMapConfig();
  }

  async removeProvider(id: string) {
    await deleteTileProvider(id);
    await mapState.loadMapConfig();
  }
}

export const adminState = new AdminState();
