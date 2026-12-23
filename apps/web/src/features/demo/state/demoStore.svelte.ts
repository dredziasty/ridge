import { authState } from "@/features/auth/state/auth.svelte";
import type { RouteProfilePlace } from "@/features/map/api/placesApi";
import type { RouteSegment } from "@/features/routes/api/routingApi";
import type {
  RouteGeometrySummary,
  RouteSummary,
  SavedRoute,
} from "@/features/routes/model/routeTypes";
import type {
  DemCropQuery,
  RouteDemData,
  RoutePlacesResponse,
  StudioConfig,
} from "@/features/studio/model/studioTypes";
import {
  computeElevationStats,
  haversineDistanceM,
  type ElevationSample,
} from "@/shared/geo/elevation";
import {
  createDemoSession,
  DISABLED_DEMO_CONFIG,
  fetchDemoConfig,
  fetchDemoRouteSegment,
  fetchDemoTerrain,
  isDemoSessionError,
} from "../api/demoApi";
import {
  buildGuestThumbnailPath,
  createGuestRouteId,
  loadGuestRoutesFromStorage,
  saveGuestRoutesToStorage,
} from "../model/demoGuestStorage";
import {
  DEMO_STUDIO_ALIAS_ID,
  guestRouteToSavedRoute,
  guestRouteToSummary,
  isGuestRouteId,
  isShowcaseRouteId,
  SHOWCASE_ROUTE_ID_PREFIX,
  showcaseItemToRouteSummary,
  type DemoConfig,
  type DemoGuestRoute,
  type ShowcaseManifest,
  type ShowcaseRouteManifestItem,
  type TurnstileGateReason,
} from "../model/demoTypes";
import {
  computePolylineSpanKm,
  simplifyPolylineForDemo,
} from "../model/polylineSimplify";
import {
  DemoSessionGateController,
  type DemoSessionGateSnapshot,
} from "./demoSessionGate";
import { DemoShowcaseCache } from "./demoShowcaseCache";

export interface DemoTerrainResult {
  dem: RouteDemData;
  places: RoutePlacesResponse;
}

class DemoStore {
  config = $state<DemoConfig>(DISABLED_DEMO_CONFIG);
  configLoaded = $state(false);
  manifest = $state<ShowcaseManifest | null>(null);
  guestRoutes = $state<DemoGuestRoute[]>(loadGuestRoutesFromStorage());

  private readonly gateController = new DemoSessionGateController();
  private readonly showcaseCache = new DemoShowcaseCache();
  gate = $state<DemoSessionGateSnapshot>(this.gateController.getSnapshot());
  private configPromise: Promise<DemoConfig> | null = null;

  enabled = $derived(this.config.enabled);
  isDemoActive = $derived(
    this.config.enabled && authState.status === "unauthenticated",
  );
  turnstileSiteKey = $derived(this.config.turnstileSiteKey);
  bounds = $derived(this.config.bounds);
  showcaseItems = $derived(this.manifest?.routes ?? []);
  defaultShowcaseId = $derived(
    this.manifest?.default_slug
      ? `${SHOWCASE_ROUTE_ID_PREFIX}${this.manifest.default_slug}`
      : (this.manifest?.routes[0]?.id ?? null),
  );
  allRouteSummaries = $derived<RouteSummary[]>([
    ...this.guestRoutes.map(guestRouteToSummary),
    ...this.showcaseItems.map(showcaseItemToRouteSummary),
  ]);

  constructor() {
    this.gateController.subscribe((snap) => {
      this.gate = snap;
    });
  }

  async loadConfig(): Promise<DemoConfig> {
    if (this.configLoaded) return this.config;
    if (this.configPromise) return this.configPromise;

    this.configPromise = (async () => {
      const cfg = await fetchDemoConfig();
      this.config = cfg;
      this.configLoaded = true;
      this.configPromise = null;
      return cfg;
    })();
    return this.configPromise;
  }

  loadShowcaseManifest(): Promise<ShowcaseManifest | null> {
    return this.showcaseCache.loadManifest(this.manifest, (loaded) => {
      this.manifest = loaded;
    });
  }

  getShowcaseMeta(id: string | null | undefined): ShowcaseRouteManifestItem | null {
    if (!id) return null;
    return this.showcaseItems.find((item) => item.id === id) ?? null;
  }

  resolveStudioRouteId(
    rawId: string | null,
    activeRouteId: string | null,
  ): string | null {
    if (rawId === DEMO_STUDIO_ALIAS_ID) {
      return activeRouteId ?? this.defaultShowcaseId;
    }
    if (!rawId) return this.defaultShowcaseId;
    if (isShowcaseRouteId(rawId) || isGuestRouteId(rawId)) return rawId;
    const bySlug = this.showcaseItems.find((item) => item.slug === rawId);
    return bySlug ? bySlug.id : this.defaultShowcaseId;
  }

  async loadRouteById(id: string): Promise<{
    route: SavedRoute;
    profilePlaces: RouteProfilePlace[];
  } | null> {
    if (isShowcaseRouteId(id)) {
      return this.showcaseCache.loadSavedRoute(id);
    }
    const guest = this.guestRoutes.find((r) => r.id === id);
    return guest
      ? { route: guestRouteToSavedRoute(guest), profilePlaces: [] }
      : null;
  }

  async listAllGeometries(): Promise<RouteGeometrySummary[]> {
    await this.loadShowcaseManifest();
    const guestGeoms: RouteGeometrySummary[] = this.guestRoutes.map((g) => ({
      id: g.id,
      name: g.name,
      distance_km: g.distance_km,
      ascent_m: g.ascent_m,
      tags: g.source === "gpx" ? ["GPX"] : ["Własna"],
      planned_for_print: false,
      print_count: 0,
      coords: g.route_coords,
      access_role: "owner",
    }));
    const showcaseGeoms = await this.showcaseCache.listGeometries(
      this.showcaseItems.map((i) => i.slug),
    );
    return [...guestGeoms, ...showcaseGeoms];
  }

  saveGuestRoute(input: {
    name: string;
    waypoints: [number, number][];
    route_coords: [number, number][];
    distance_km: number;
    elevation_profile: ElevationSample[] | null;
    source: "gpx" | "routed";
    track_timestamps?: (number | null)[] | null;
  }): DemoGuestRoute {
    const stats = computeElevationStats(input.elevation_profile);
    const created: DemoGuestRoute = {
      id: createGuestRouteId(),
      name: input.name.trim() || "Trasa demo",
      distance_km: input.distance_km,
      ascent_m: stats?.ascentM ?? null,
      waypoints: input.waypoints,
      route_coords: input.route_coords,
      elevation_profile: input.elevation_profile,
      source: input.source,
      track_timestamps: input.track_timestamps ?? null,
      studio_config: null,
      thumbnail_path: buildGuestThumbnailPath(input.route_coords),
      created_at: new Date().toISOString(),
    };
    this.guestRoutes = [created, ...this.guestRoutes];
    saveGuestRoutesToStorage(this.guestRoutes);
    return created;
  }

  updateGuestRoute(
    id: string,
    patch: Partial<{
      name: string;
      waypoints: [number, number][];
      route_coords: [number, number][];
      distance_km: number;
      elevation_profile: ElevationSample[] | null;
      source: "gpx" | "routed";
      track_timestamps: (number | null)[] | null;
    }>,
  ): DemoGuestRoute | null {
    const existing = this.guestRoutes.find((r) => r.id === id);
    if (!existing) return null;
    const nextCoords = patch.route_coords ?? existing.route_coords;
    const nextProfile =
      patch.elevation_profile !== undefined
        ? patch.elevation_profile
        : existing.elevation_profile;
    const stats = computeElevationStats(nextProfile);
    const updated: DemoGuestRoute = {
      ...existing,
      ...patch,
      name:
        patch.name !== undefined
          ? patch.name.trim() || existing.name
          : existing.name,
      route_coords: nextCoords,
      elevation_profile: nextProfile,
      ascent_m: stats?.ascentM ?? existing.ascent_m,
      thumbnail_path:
        patch.route_coords !== undefined
          ? buildGuestThumbnailPath(nextCoords)
          : existing.thumbnail_path,
    };
    this.guestRoutes = this.guestRoutes.map((r) => (r.id === id ? updated : r));
    saveGuestRoutesToStorage(this.guestRoutes);
    return updated;
  }

  deleteGuestRoute(id: string): boolean {
    if (!isGuestRouteId(id)) return false;
    const before = this.guestRoutes.length;
    this.guestRoutes = this.guestRoutes.filter((r) => r.id !== id);
    if (this.guestRoutes.length === before) return false;
    saveGuestRoutesToStorage(this.guestRoutes);
    return true;
  }

  saveLocalStudioConfig(routeId: string, config: StudioConfig): void {
    if (isGuestRouteId(routeId)) {
      this.guestRoutes = this.guestRoutes.map((r) =>
        r.id === routeId ? { ...r, studio_config: config } : r,
      );
      saveGuestRoutesToStorage(this.guestRoutes);
      return;
    }
    if (isShowcaseRouteId(routeId)) {
      this.showcaseCache.saveStudioConfig(routeId, config);
    }
  }

  submitTurnstileToken(token: string): Promise<boolean> {
    return this.gateController.submitToken(token, createDemoSession);
  }

  cancelTurnstileGate(): void {
    this.gateController.cancel();
  }

  private async runWithDemoSession<T>(
    reason: TurnstileGateReason,
    task: () => Promise<T>,
    signal?: AbortSignal,
  ): Promise<T> {
    await this.gateController.ensureVerified(reason, signal);
    try {
      return await task();
    } catch (err) {
      if (isDemoSessionError(err) && !signal?.aborted) {
        this.gateController.invalidateSession();
        await this.gateController.ensureVerified(reason, signal);
        return await task();
      }
      throw err;
    }
  }

  async fetchDemoSegment(
    from: [number, number],
    to: [number, number],
    signal?: AbortSignal,
  ): Promise<RouteSegment> {
    const distKm = haversineDistanceM(from, to) / 1000;
    if (distKm > this.bounds.maxRoutingDistanceKm) {
      throw new Error(
        `Odcinek (${distKm.toFixed(1)} km) przekracza limit trybu demo (${this.bounds.maxRoutingDistanceKm} km).`,
      );
    }
    return this.runWithDemoSession(
      "routing",
      () => fetchDemoRouteSegment(from, to, signal),
      signal,
    );
  }

  async loadStudioTerrain(
    routeId: string,
    routeCoords: [number, number][],
    crop: DemCropQuery,
    maxGrid: number,
    signal?: AbortSignal,
  ): Promise<DemoTerrainResult> {
    if (isShowcaseRouteId(routeId)) {
      return this.showcaseCache.loadTerrain(
        routeId,
        routeCoords,
        crop,
        maxGrid,
        signal,
      );
    }

    const spanKm = computePolylineSpanKm(routeCoords);
    if (spanKm > this.bounds.maxTerrainSpanKm) {
      throw new Error(
        `Rozpiętość trasy (${spanKm.toFixed(1)} km) przekracza limit trybu demo (${this.bounds.maxTerrainSpanKm} km). Przytnij ślad przed otwarciem w Studio 3D.`,
      );
    }

    const simplified = simplifyPolylineForDemo(
      routeCoords,
      this.bounds.maxTerrainPoints,
      this.bounds.maxTerrainBodyBytes,
    );
    const cappedGrid = Math.min(maxGrid, this.bounds.maxTerrainGrid);

    return this.runWithDemoSession(
      "terrain",
      () => fetchDemoTerrain(simplified, crop, cappedGrid, 15, signal),
      signal,
    );
  }
}

export const demoStore = new DemoStore();
