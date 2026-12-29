import { mapState } from "@/features/map/state/map.svelte";
import type { StudioConfig } from "@/features/studio/model/studioTypes";
import type {
  CreateRoutePrintPayload,
  RouteSharePermission,
  UpdateRouteMetaPatch,
} from "../api/routesApi";
import type { RouteSortBy, RouteSortDir } from "../model/routeSort";
import {
  ROUTE_COLORS,
  SUGGESTED_ROUTE_TAGS,
  type PrintStatusFilter,
  type RouteColor,
  type RouteOwnershipFilter,
} from "./routeConstants";
import { RouteCollectionState } from "./routeCollection.svelte";
import { RouteEditorState } from "./routeEditor.svelte";
import {
  downloadRouteAsGpx,
  exportSavedRouteAsGpx,
  parseGpxFile,
} from "./routeGpx";
import {
  loadRouteIntoEditor,
  persistEditedRoute,
  persistNewRoute,
  refreshRouteElevation,
  updateRouteStatsExclusion,
  type LoadRouteOptions,
} from "./routePersistence";
import { RouteProfileState } from "./routeProfile.svelte";
import { RouteRealtimeState } from "./routeRealtime.svelte";

export {
  ROUTE_COLORS,
  SUGGESTED_ROUTE_TAGS,
  type PrintStatusFilter,
  type RouteColor,
  type RouteOwnershipFilter,
  type RouteSortBy,
  type RouteSortDir,
};

class RouteState {
  readonly profile = new RouteProfileState();
  readonly editor = new RouteEditorState(this.profile, (msg) => {
    this.actionError = msg;
  });
  readonly collection = new RouteCollectionState();
  readonly realtime: RouteRealtimeState;

  actionError = $state<string | null>(null);

  constructor() {
    this.realtime = new RouteRealtimeState(this.persistenceDeps);
  }

  get syncNotice() { return this.realtime.syncNotice; }
  get remoteGeometryConflict() { return this.realtime.remoteGeometryConflict; }
  dismissSyncNotice() { this.realtime.dismissSyncNotice(); }
  dismissGeometryConflict() { this.realtime.dismissGeometryConflict(); }
  reloadConflictingRoute() { return this.realtime.reloadConflictingRoute(); }
  clearActionError() { this.actionError = null; }
  private setError = (msg: string) => { this.actionError = msg; };

  private get persistenceDeps() {
    return {
      editor: this.editor,
      profile: this.profile,
      collection: this.collection,
      setError: this.setError,
    };
  }

  get elevationProfile() { return this.profile.elevationProfile; }
  get ascentM() { return this.profile.ascentM; }
  get descentM() { return this.profile.descentM; }
  get minElevationM() { return this.profile.minElevationM; }
  get maxElevationM() { return this.profile.maxElevationM; }
  get estimatedMinutes() { return this.profile.estimatedMinutes; }
  get gotPoints() { return this.profile.gotPoints; }
  get hoverDistanceM() { return this.profile.hoverDistanceM; }
  set hoverDistanceM(v: number | null) { this.profile.hoverDistanceM = v; }
  get trimRangeM() { return this.profile.trimRangeM; }
  get routeProfilePlaces() { return this.profile.routeProfilePlaces; }
  set routeProfilePlaces(v) { this.profile.routeProfilePlaces = v; }
  get hoveredPoiId() { return this.profile.hoveredPoiId; }
  set hoveredPoiId(v: string | null) { this.profile.hoveredPoiId = v; }

  get waypoints() { return this.editor.waypoints; }
  get routeCoords() { return this.editor.routeCoords; }
  get trackTimestamps() { return this.editor.trackTimestamps; }
  get hasTrackTimestamps() {
    return Boolean(this.editor.trackTimestamps?.some((t) => t !== null));
  }
  get distanceKm() { return this.editor.distanceKm; }
  get cumulativeDistancesM() { return this.editor.cumulativeDistancesM; }
  get isRouting() { return this.editor.isRouting; }
  get isSaving() { return this.editor.isSaving; }
  get isRefreshingElevation() { return this.editor.isRefreshingElevation; }
  get isGpxTrack() { return this.editor.isGpxTrack; }
  get routeColor() {
    return this.editor.canEditWaypoints
      ? mapState.planningRouteColor
      : mapState.displayRouteColor;
  }
  get activeRouteId() { return this.editor.activeRouteId; }
  get activeRouteAccessRole() { return this.editor.activeRouteAccessRole; }
  get activeRouteOwnerName() { return this.editor.activeRouteOwnerName; }
  get activeStudioConfig() { return this.editor.activeStudioConfig; }
  set activeStudioConfig(v: StudioConfig | null) { this.editor.activeStudioConfig = v; }
  get pendingStudioConfigOverride() { return this.editor.pendingStudioConfigOverride; }
  get editingRouteId() { return this.editor.editingRouteId; }
  get isEditDirty() { return this.editor.isEditDirty; }
  get isEditingSaved() { return this.editor.isEditingSaved; }
  get canEditActiveRoute() { return this.editor.canEditActiveRoute; }
  get canEditWaypoints() { return this.editor.canEditWaypoints; }

  get savedRoutes() { return this.collection.savedRoutes; }
  get showAllRoutesOnMap() { return this.collection.showAllRoutesOnMap; }
  get allRouteGeometries() { return this.collection.allRouteGeometries; }
  get isLoadingGeometries() { return this.collection.isLoadingGeometries; }
  get fitAllRoutesTrigger() { return this.collection.fitAllRoutesTrigger; }
  get searchQuery() { return this.collection.searchQuery; }
  set searchQuery(v: string) { this.collection.searchQuery = v; }
  get selectedTagFilter() { return this.collection.selectedTagFilter; }
  set selectedTagFilter(v: string | null) { this.collection.selectedTagFilter = v; }
  get printStatusFilter() { return this.collection.printStatusFilter; }
  set printStatusFilter(v: PrintStatusFilter) { this.collection.printStatusFilter = v; }
  get ownershipFilter() { return this.collection.ownershipFilter; }
  set ownershipFilter(v: RouteOwnershipFilter) { this.collection.ownershipFilter = v; }
  get sortBy() { return this.collection.sortBy; }
  get sortDir() { return this.collection.sortDir; }
  setSortBy(v: RouteSortBy) { this.collection.setSortBy(v); }
  toggleSortDir() { this.collection.toggleSortDir(); }
  get hasSharedRoutes() { return this.collection.hasSharedRoutes; }
  get availableTags() { return this.collection.availableTags; }
  get filteredSavedRoutes() { return this.collection.filteredSavedRoutes; }
  get filteredRouteIdSet() { return this.collection.filteredRouteIdSet; }

  hoverPoint = $derived(
    this.profile.computeHoverPoint(
      this.editor.routeCoords,
      this.editor.cumulativeDistancesM,
    ),
  );
  totalReferenceDistanceM = $derived(
    this.profile.computeTotalReferenceDistanceM(
      this.editor.cumulativeDistancesM,
    ),
  );

  get activeRouteName(): string | null {
    const id = this.editor.activeRouteId;
    if (!id) return null;
    return this.collection.savedRoutes.find((r) => r.id === id)?.name ?? null;
  }

  get activeRouteSummary() {
    const id = this.editor.activeRouteId;
    if (!id) return null;
    return this.collection.savedRoutes.find((r) => r.id === id) ?? null;
  }

  setHoverFromLngLat(lngLat: [number, number] | null) {
    this.profile.setHoverFromLngLat(
      this.editor.routeCoords,
      this.editor.cumulativeDistancesM,
      lngLat,
    );
  }

  beginEditingSavedRoute() { this.editor.beginEditingSavedRoute(); }
  cancelEditingSavedRoute() { this.editor.cancelEditingSavedRoute(); }
  startTrim() { this.editor.startTrim(this.totalReferenceDistanceM); }
  setTrimRange(startM: number, endM: number) {
    this.profile.setTrimRange(this.totalReferenceDistanceM, startM, endM);
  }
  cancelTrim() { this.profile.trimRangeM = null; }
  applyTrim() { return this.editor.applyTrim(); }
  addPoint(coord: [number, number]) { return this.editor.addPoint(coord); }
  moveWaypoint(i: number, c: [number, number]) { return this.editor.moveWaypoint(i, c); }
  insertWaypoint(i: number, c: [number, number]) { return this.editor.insertWaypoint(i, c); }
  insertWaypointOnRoute(c: [number, number]) { return this.editor.insertWaypointOnRoute(c); }
  removeWaypoint(i: number) { return this.editor.removeWaypoint(i); }
  reverseRoute() { return this.editor.reverseRoute(); }
  makeOutAndBack() { return this.editor.makeOutAndBack(); }
  undoPoint() { return this.editor.undoPoint(); }
  clearRoute() {
    this.realtime.dismissGeometryConflict();
    this.editor.clearRoute();
  }
  setPendingStudioConfigOverride(cfg: StudioConfig | null) {
    this.editor.pendingStudioConfigOverride = cfg;
  }

  exportCurrentGpx(fallbackName?: string) {
    if (this.editor.routeCoords.length < 2) return;
    const name = fallbackName?.trim() || this.activeRouteName || "Trasa Ridge";
    downloadRouteAsGpx(
      name,
      this.editor.routeCoords,
      this.profile.elevationProfile,
      this.editor.trackTimestamps,
    );
  }

  async exportRouteGpxById(id: string) {
    if (this.editor.activeRouteId === id && this.editor.routeCoords.length >= 2) {
      this.exportCurrentGpx();
      return;
    }
    try {
      await exportSavedRouteAsGpx(id);
    } catch (error) {
      this.setError(
        error instanceof Error ? error.message : "Nie udało się wyeksportować GPX",
      );
    }
  }

  async importGpxFile(file: File): Promise<string | null> {
    this.actionError = null;
    try {
      const parsed = await parseGpxFile(file);
      this.editor.cancelRouting();
      this.editor.isGpxTrack = true;
      this.editor.routeCoords = parsed.coords;
      this.editor.trackTimestamps = parsed.timestamps;
      this.editor.pendingTripDate = parsed.tripDate;
      this.editor.waypoints = [
        parsed.coords[0],
        parsed.coords[parsed.coords.length - 1],
      ];
      this.editor.distanceKm = parsed.distanceKm;
      this.profile.setElevationFromProfile(parsed.elevationProfile);
      this.editor.activeRouteId = null;
      this.editor.activeStudioConfig = null;
      this.editor.clearEditSession();
      mapState.triggerFitRoute();
      return parsed.name;
    } catch (error) {
      console.error("Błąd importu GPX:", error);
      this.actionError =
        error instanceof Error ? error.message : "Nie udało się wczytać GPX";
      return null;
    }
  }

  loadRouteProfilePlaces(coords: [number, number][], signal?: AbortSignal) {
    return this.profile.loadRouteProfilePlaces(coords, signal);
  }
  loadShareDialogData(routeId: string) {
    return this.collection.loadShareDialogData(routeId);
  }
  upsertShare(routeId: string, userId: string, permission: RouteSharePermission) {
    return this.collection.upsertShare(routeId, userId, permission, this.setError);
  }
  removeShare(routeId: string, targetUserId: string) {
    return this.collection.removeShare(routeId, targetUserId, this.setError);
  }
  refreshSavedRoutes() { return this.collection.refreshSavedRoutes(this.setError); }
  refreshAllRouteGeometries() { return this.collection.refreshAllRouteGeometries(); }
  setShowAllRoutesOnMap(enabled: boolean, fitBounds = false, opts: { persist?: boolean } = {}) {
    return this.collection.setShowAllRoutesOnMap(enabled, fitBounds, opts);
  }
  triggerFitAllRoutes() { this.collection.triggerFitAllRoutes(); }
  updateRouteMeta(id: string, patch: UpdateRouteMetaPatch) {
    return this.collection.updateRouteMeta(id, patch, this.setError);
  }
  async togglePlannedForPrint(id: string): Promise<boolean> {
    const existing = this.collection.savedRoutes.find((r) => r.id === id);
    if (!existing) return false;
    return (await this.updateRouteMeta(id, { planned_for_print: !existing.planned_for_print })) !== null;
  }
  setExcludeFromStats(id: string, excludeFromStats: boolean) {
    return updateRouteStatsExclusion(this.persistenceDeps, id, excludeFromStats);
  }
  async toggleExcludeFromStats(id: string): Promise<boolean> {
    const existing = this.collection.savedRoutes.find((r) => r.id === id);
    if (!existing) return false;
    return (await this.setExcludeFromStats(id, !existing.exclude_from_stats)) !== null;
  }
  fetchPrints(routeId: string) { return this.collection.fetchPrints(routeId); }
  logRoutePrint(routeId: string, payload: CreateRoutePrintPayload) {
    return this.collection.logRoutePrint(routeId, payload, this.setError);
  }
  deletePrintEntry(routeId: string, printId: string) {
    return this.collection.deletePrintEntry(routeId, printId, this.setError);
  }
  copyRouteToMine(id: string, name?: string) {
    return this.collection.copyRouteToMine(id, name, this.setError);
  }
  leaveRoute(id: string) {
    return this.collection.leaveRoute(
      id,
      () => { if (this.editor.activeRouteId === id) this.editor.clearRoute(); },
      this.setError,
    );
  }
  removeSavedRoute(id: string) {
    return this.collection.removeSavedRoute(
      id,
      () => { if (this.editor.activeRouteId === id) this.editor.clearRoute(); },
      this.setError,
    );
  }
  renameSavedRoute(id: string, name: string) {
    return this.collection.renameSavedRoute(id, name, this.setError);
  }

  saveCurrentRoute(name: string) {
    return persistNewRoute(this.persistenceDeps, name);
  }
  async saveEditedRoute() {
    const ok = await persistEditedRoute(this.persistenceDeps);
    if (ok) this.realtime.dismissGeometryConflict();
    return ok;
  }
  async saveEditedAsCopy(name: string): Promise<boolean> {
    if (this.editor.routeCoords.length < 2 || this.editor.isRouting || this.editor.isSaving) {
      return false;
    }
    const copyName = name.trim() || `${this.activeRouteName ?? "Trasa"} (kopia)`;
    await this.saveCurrentRoute(copyName);
    this.editor.activeStudioConfig = null;
    mapState.isDrawing = false;
    return true;
  }
  loadSavedRoute(id: string, options?: LoadRouteOptions) {
    return loadRouteIntoEditor(this.persistenceDeps, id, options);
  }
  refreshActiveRouteElevation() {
    return refreshRouteElevation(this.persistenceDeps);
  }

  resetForLogout() {
    this.realtime.reset();
    this.editor.clearRoute();
    this.collection.reset();
    this.editor.pendingStudioConfigOverride = null;
    this.actionError = null;
  }
}

export const routeState = new RouteState();
