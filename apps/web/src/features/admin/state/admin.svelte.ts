import {
  clearServerTileCache,
  createTileProvider,
  deleteTileProvider,
  fetchAdminDbStats,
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
  type UpdateProviderPayload,
} from "../api/adminApi";
import {
  LEGACY_TILE_SW_CACHE_NAMES,
  TILE_SW_CACHE_NAME,
} from "@/shared/api/apiClient";
import { mapState } from "@/features/map/state/map.svelte";

export type {
  AdminUser,
  CacheStats,
  CreateProviderPayload,
  DbStats,
  DbTableStat,
  UpdateProviderPayload,
};

class AdminState {
  cacheStats = $state<CacheStats | null>(null);
  dbStats = $state<DbStats | null>(null);
  dbStatsLoading = $state(false);
  dbStatsError = $state<string | null>(null);

  users = $state<AdminUser[]>([]);
  usersLoading = $state(false);
  usersError = $state<string | null>(null);

  reset() {
    this.cacheStats = null;
    this.dbStats = null;
    this.dbStatsError = null;
    this.users = [];
    this.usersError = null;
  }

  async loadCacheStats() {
    try {
      this.cacheStats = await fetchTileCacheStats();
    } catch (err) {
      console.error("Błąd pobierania statystyk cache:", err);
    }
  }

  async loadDbStats() {
    this.dbStatsLoading = true;
    this.dbStatsError = null;
    try {
      this.dbStats = await fetchAdminDbStats();
    } catch (err) {
      console.error("Błąd pobierania statystyk PostgreSQL:", err);
      this.dbStatsError =
        err instanceof Error ? err.message : "Błąd pobierania statystyk";
    } finally {
      this.dbStatsLoading = false;
    }
  }

  async loadUsers() {
    this.usersLoading = true;
    this.usersError = null;
    try {
      this.users = await listAdminUsers();
    } catch (err) {
      console.error("Błąd pobierania listy użytkowników:", err);
      this.usersError =
        err instanceof Error ? err.message : "Błąd pobierania użytkowników";
    } finally {
      this.usersLoading = false;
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
