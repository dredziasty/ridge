import { listPeerUsers, type PeerUser } from "@/features/auth/api/authApi";
import { demoStore } from "@/features/demo/state/demoStore.svelte";
import { mapState } from "@/features/map/state/map.svelte";
import {
  copySavedRoute,
  createRoutePrint,
  deleteRoutePrint,
  deleteRouteShare,
  deleteSavedRoute,
  leaveSharedRoute,
  listRouteGeometries,
  listRoutePrints,
  listRouteShares,
  listSavedRoutes,
  renameSavedRoute,
  updateSavedRouteMeta,
  upsertRouteShare,
  type CreateRoutePrintPayload,
  type RouteGeometrySummary,
  type RoutePrintEntry,
  type RouteShareEntry,
  type RouteSharePermission,
  type RouteSummary,
  type UpdateRouteMetaPatch,
} from "../api/routesApi";
import {
  loadRouteSortPreference,
  saveRouteSortPreference,
  sortRoutes,
  type RouteSortBy,
  type RouteSortDir,
} from "../model/routeSort";
import type {
  PrintStatusFilter,
  RouteOwnershipFilter,
} from "./routeConstants";

const initialSort = loadRouteSortPreference();

export class RouteCollectionState {
  savedRoutes = $state<RouteSummary[]>([]);
  showAllRoutesOnMap = $state(false);
  allRouteGeometries = $state<RouteGeometrySummary[]>([]);
  isLoadingGeometries = $state(false);
  fitAllRoutesTrigger = $state(0);

  searchQuery = $state("");
  selectedTagFilter = $state<string | null>(null);
  printStatusFilter = $state<PrintStatusFilter>("all");
  ownershipFilter = $state<RouteOwnershipFilter>("all");
  sortBy = $state<RouteSortBy>(initialSort.by);
  sortDir = $state<RouteSortDir>(initialSort.dir);

  hasSharedRoutes = $derived(
    this.savedRoutes.some((r) => r.access_role !== "owner"),
  );

  availableTags = $derived.by(() => {
    const counts = new Map<string, number>();
    for (const r of this.savedRoutes) {
      for (const tag of r.tags ?? []) {
        counts.set(tag, (counts.get(tag) ?? 0) + 1);
      }
    }
    return Array.from(counts.entries())
      .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0], "pl"))
      .map(([tag, count]) => ({ tag, count }));
  });

  filteredSavedRoutes = $derived.by(() => {
    const q = this.searchQuery.trim().toLowerCase();
    const tag = this.selectedTagFilter;
    const status = this.printStatusFilter;
    const ownership = this.ownershipFilter;

    const filtered = this.savedRoutes.filter((r) => {
      if (ownership === "mine" && r.access_role !== "owner") return false;
      if (ownership === "shared" && r.access_role === "owner") return false;
      if (q) {
        const nameMatch = r.name.toLowerCase().includes(q);
        const tagMatch = (r.tags ?? []).some((t) => t.toLowerCase().includes(q));
        const ownerMatch = (r.owner_display_name || r.owner_username || "")
          .toLowerCase()
          .includes(q);
        if (!nameMatch && !tagMatch && !ownerMatch) return false;
      }
      if (tag && !(r.tags ?? []).includes(tag)) return false;
      if (status === "planned" && !r.planned_for_print) return false;
      if (status === "printed" && (r.print_count ?? 0) <= 0) return false;
      if (
        status === "unprinted" &&
        ((r.print_count ?? 0) > 0 || r.planned_for_print)
      ) {
        return false;
      }
      return true;
    });

    return sortRoutes(filtered, this.sortBy, this.sortDir);
  });

  setSortBy(next: RouteSortBy) {
    this.sortBy = next;
    saveRouteSortPreference({ by: this.sortBy, dir: this.sortDir });
  }

  toggleSortDir() {
    this.sortDir = this.sortDir === "desc" ? "asc" : "desc";
    saveRouteSortPreference({ by: this.sortBy, dir: this.sortDir });
  }

  filteredRouteIdSet = $derived(
    new Set(this.filteredSavedRoutes.map((r) => r.id)),
  );

  reset() {
    this.savedRoutes = [];
    this.allRouteGeometries = [];
    this.showAllRoutesOnMap = false;
    this.searchQuery = "";
    this.selectedTagFilter = null;
    this.printStatusFilter = "all";
    this.ownershipFilter = "all";
  }

  async refreshSavedRoutes(onError: (msg: string) => void) {
    if (demoStore.isDemoActive) {
      await demoStore.loadShowcaseManifest();
      this.savedRoutes = demoStore.allRouteSummaries;
      if (this.showAllRoutesOnMap) void this.refreshAllRouteGeometries();
      return;
    }
    try {
      this.savedRoutes = await listSavedRoutes();
      if (this.showAllRoutesOnMap) {
        void this.refreshAllRouteGeometries();
      }
    } catch (err) {
      console.error("Błąd pobierania zapisanych tras:", err);
      onError(
        err instanceof Error
          ? err.message
          : "Nie udało się pobrać zapisanych tras",
      );
    }
  }

  async refreshAllRouteGeometries() {
    if (this.isLoadingGeometries) return;
    this.isLoadingGeometries = true;
    try {
      this.allRouteGeometries = demoStore.isDemoActive
        ? await demoStore.listAllGeometries()
        : await listRouteGeometries();
    } catch (err) {
      console.error("Błąd pobierania geometrii tras:", err);
    } finally {
      this.isLoadingGeometries = false;
    }
  }

  async setShowAllRoutesOnMap(
    enabled: boolean,
    fitBounds = false,
    options: { persist?: boolean } = {},
  ) {
    this.showAllRoutesOnMap = enabled;
    if (options.persist !== false) {
      mapState.setShowAllRoutesPreference(enabled);
    }
    if (enabled) {
      await this.refreshAllRouteGeometries();
      if (fitBounds && this.allRouteGeometries.length > 0) {
        this.fitAllRoutesTrigger++;
      }
    }
  }

  triggerFitAllRoutes() {
    this.fitAllRoutesTrigger++;
  }

  async updateRouteMeta(
    id: string,
    patch: UpdateRouteMetaPatch,
    onError: (msg: string) => void,
  ): Promise<RouteSummary | null> {
    try {
      const updated = await updateSavedRouteMeta(id, patch);
      this.savedRoutes = this.savedRoutes.map((item) =>
        item.id === id ? updated : item,
      );
      this.allRouteGeometries = this.allRouteGeometries.map((g) =>
        g.id === id
          ? {
              ...g,
              name: updated.name,
              tags: updated.tags,
              planned_for_print: updated.planned_for_print,
              print_count: updated.print_count,
            }
          : g,
      );
      return updated;
    } catch (err) {
      console.error("Błąd aktualizacji metadanych trasy:", err);
      onError(
        err instanceof Error
          ? err.message
          : "Nie udało się zaktualizować metadanych trasy",
      );
      return null;
    }
  }

  async fetchPrints(routeId: string): Promise<RoutePrintEntry[]> {
    return listRoutePrints(routeId);
  }

  async logRoutePrint(
    routeId: string,
    payload: CreateRoutePrintPayload,
    onError: (msg: string) => void,
  ): Promise<RoutePrintEntry> {
    const entry = await createRoutePrint(routeId, payload);
    await this.refreshSavedRoutes(onError);
    return entry;
  }

  async deletePrintEntry(
    routeId: string,
    printId: string,
    onError: (msg: string) => void,
  ): Promise<void> {
    await deleteRoutePrint(routeId, printId);
    await this.refreshSavedRoutes(onError);
  }

  async loadShareDialogData(
    routeId: string,
  ): Promise<{ peers: PeerUser[]; shares: RouteShareEntry[] }> {
    const [peers, shares] = await Promise.all([
      listPeerUsers(),
      listRouteShares(routeId),
    ]);
    return { peers, shares };
  }

  async upsertShare(
    routeId: string,
    userId: string,
    permission: RouteSharePermission,
    onError: (msg: string) => void,
  ): Promise<RouteShareEntry> {
    const entry = await upsertRouteShare(routeId, userId, permission);
    await this.refreshSavedRoutes(onError);
    return entry;
  }

  async removeShare(
    routeId: string,
    targetUserId: string,
    onError: (msg: string) => void,
  ): Promise<void> {
    await deleteRouteShare(routeId, targetUserId);
    await this.refreshSavedRoutes(onError);
  }

  async copyRouteToMine(
    id: string,
    name: string | undefined,
    onError: (msg: string) => void,
  ): Promise<RouteSummary | null> {
    try {
      const copied = await copySavedRoute(id, name);
      await this.refreshSavedRoutes(onError);
      return copied;
    } catch (err) {
      console.error("Błąd kopiowania trasy:", err);
      onError(
        err instanceof Error ? err.message : "Nie udało się skopiować trasy",
      );
      return null;
    }
  }

  async leaveRoute(
    id: string,
    onClearedIfActive: () => void,
    onError: (msg: string) => void,
  ): Promise<boolean> {
    try {
      await leaveSharedRoute(id);
      onClearedIfActive();
      await this.refreshSavedRoutes(onError);
      return true;
    } catch (err) {
      console.error("Błąd opuszczania udostępnionej trasy:", err);
      onError(
        err instanceof Error ? err.message : "Nie udało się opuścić trasy",
      );
      return false;
    }
  }

  async removeSavedRoute(
    id: string,
    onClearedIfActive: () => void,
    onError: (msg: string) => void,
  ) {
    if (demoStore.isDemoActive) {
      demoStore.deleteGuestRoute(id);
      onClearedIfActive();
      await this.refreshSavedRoutes(onError);
      return;
    }
    try {
      await deleteSavedRoute(id);
      onClearedIfActive();
      await this.refreshSavedRoutes(onError);
    } catch (err) {
      console.error("Błąd usuwania trasy:", err);
      onError(
        err instanceof Error ? err.message : "Nie udało się usunąć trasy",
      );
    }
  }

  async renameSavedRoute(
    id: string,
    name: string,
    onError: (msg: string) => void,
  ): Promise<boolean> {
    const trimmed = name.trim();
    if (!trimmed) return false;
    try {
      const updated = await renameSavedRoute(id, trimmed);
      this.savedRoutes = this.savedRoutes.map((item) =>
        item.id === id ? updated : item,
      );
      return true;
    } catch (err) {
      console.error("Błąd zmiany nazwy trasy:", err);
      onError(
        err instanceof Error ? err.message : "Nie udało się zmienić nazwy trasy",
      );
      return false;
    }
  }
}
