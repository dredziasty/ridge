import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import { resolveActiveBasemapId } from "@/shared/geo/mapStyles";
import type {
  BasemapProvider,
  MapConfig,
  MapLayersState,
} from "@/shared/geo/mapTypes";
import {
  DEFAULT_DISPLAY_ROUTE_COLOR,
  DEFAULT_PLANNING_ROUTE_COLOR,
  sanitizeHexColor,
} from "@/shared/geo/routeColors";
import {
  fetchAuthStatus,
  saveUserMapSettings,
  type UserMapSettings,
} from "@/features/auth/api/authApi";
import {
  clearRecentPlaces,
  deleteRecentPlace,
  listRecentPlaces,
  recordRecentPlace,
  searchPlaces,
  type PlaceResult,
  type PlaceSearchResponse,
} from "../api/placesApi";
import { fetchMapConfig } from "../api/tilesApi";
import {
  buildUserMapSettingsPayload,
  DEFAULT_BASEMAP,
  DEFAULT_EXAGGERATION,
  defaultMapLayers,
  normalizeUserMapSettings,
} from "../lib/mapSettings";

export type { BasemapProvider, MapConfig, MapLayersState };

interface MapCameraActions {
  zoomIn: () => void;
  zoomOut: () => void;
  resetNorth: () => void;
  flyTo: (lon: number, lat: number, zoom?: number) => void;
}

const MAX_RECENT_SEARCHES = 8;

class MapState {
  basemap = $state(DEFAULT_BASEMAP);
  exaggeration = $state(DEFAULT_EXAGGERATION);
  is3D = $state(true);
  isDrawing = $state(false);
  bearing = $state(0);
  pitch = $state(45);
  selectedPlace = $state<PlaceResult | null>(null);
  layers = $state<MapLayersState>(defaultMapLayers());
  showAllRoutesPreference = $state(false);
  planningRouteColor = $state<string>(DEFAULT_PLANNING_ROUTE_COLOR);
  displayRouteColor = $state<string>(DEFAULT_DISPLAY_ROUTE_COLOR);

  recentSearches = $state<PlaceResult[]>([]);

  mapConfig = $state<MapConfig | null>(null);
  fitRouteTrigger = $state(0);
  hydratedForUserId = $state<string | null>(null);

  private cameraActions: MapCameraActions | null = null;
  private saveTimer: ReturnType<typeof setTimeout> | null = null;
  private saveAbort: AbortController | null = null;
  private recentLoadedForUserId: string | null = null;
  private mapConfigRefreshTimer: ReturnType<typeof setTimeout> | null = null;
  private recentRefreshTimer: ReturnType<typeof setTimeout> | null = null;
  private userSettingsRefreshTimer: ReturnType<typeof setTimeout> | null = null;
  private demoMode = false;
  private demoMapConfig: MapConfig | null = null;

  constructor() {
    subscribeRealtime((frame) => this.handleRealtimeFrame(frame));
  }

  private handleRealtimeFrame(frame: RealtimeFrame) {
    if (this.demoMode || !this.hydratedForUserId) return;

    if (frame.type === "map_config_changed") {
      if (this.mapConfigRefreshTimer !== null) clearTimeout(this.mapConfigRefreshTimer);
      this.mapConfigRefreshTimer = setTimeout(() => {
        this.mapConfigRefreshTimer = null;
        void this.loadMapConfig();
      }, 250);
      return;
    }

    if (frame.type === "recent_places_changed") {
      if (this.recentRefreshTimer !== null) clearTimeout(this.recentRefreshTimer);
      this.recentRefreshTimer = setTimeout(() => {
        this.recentRefreshTimer = null;
        void this.refreshRecentSearches();
      }, 250);
      return;
    }

    if (frame.type === "user_map_settings_changed") {
      if (this.userSettingsRefreshTimer !== null) clearTimeout(this.userSettingsRefreshTimer);
      this.userSettingsRefreshTimer = setTimeout(() => {
        this.userSettingsRefreshTimer = null;
        void this.refreshUserMapSettings();
      }, 200);
      return;
    }

    if (frame.type === "reconnected" || frame.type === "resync") {
      void this.loadMapConfig();
      void this.refreshRecentSearches();
      void this.refreshUserMapSettings();
    }
  }

  registerCameraActions(actions: MapCameraActions | null) {
    this.cameraActions = actions;
  }

  zoomIn() { this.cameraActions?.zoomIn(); }
  zoomOut() { this.cameraActions?.zoomOut(); }
  resetNorth() { this.cameraActions?.resetNorth(); }
  flyTo(lon: number, lat: number, zoom = 13) { this.cameraActions?.flyTo(lon, lat, zoom); }
  triggerFitRoute() { this.fitRouteTrigger++; }

  private applyMapConfig(config: MapConfig) {
    this.mapConfig = config;
    this.basemap = resolveActiveBasemapId(this.basemap, config);
  }

  hydrateForDemo(config: MapConfig) {
    this.demoMode = true;
    this.demoMapConfig = config;
    this.hydratedForUserId = null;
    this.recentLoadedForUserId = null;
    this.recentSearches = [];
    this.applyMapConfig(config);
  }

  hydrateFromUserSettings(userId: string, settings?: UserMapSettings | null) {
    this.demoMode = false;
    this.demoMapConfig = null;
    this.hydratedForUserId = userId;
    if (!settings) return;
    const normalized = normalizeUserMapSettings(settings);
    if (normalized.basemap) {
      this.basemap = normalized.basemap;
    }
    this.is3D = normalized.is3D;
    this.pitch = normalized.is3D ? 45 : 0;
    this.exaggeration = normalized.exaggeration;
    this.layers = normalized.layers;
    this.showAllRoutesPreference = normalized.showAllRoutes;
    this.planningRouteColor = normalized.planningRouteColor;
    this.displayRouteColor = normalized.displayRouteColor;
  }

  async refreshUserMapSettings() {
    const userId = this.hydratedForUserId;
    if (!userId) return;
    try {
      const res = await fetchAuthStatus();
      if (res.authenticated && res.user?.id === userId && res.user.map_settings) {
        const normalized = normalizeUserMapSettings(res.user.map_settings);
        this.planningRouteColor = normalized.planningRouteColor;
        this.displayRouteColor = normalized.displayRouteColor;
      }
    } catch {
      // Non-critical background sync refresh.
    }
  }

  private scheduleSettingsSave(delayMs = 150) {
    if (!this.hydratedForUserId) return;
    if (this.saveTimer !== null) {
      clearTimeout(this.saveTimer);
    }
    this.saveTimer = setTimeout(() => {
      this.saveTimer = null;
      this.saveAbort?.abort();
      const controller = new AbortController();
      this.saveAbort = controller;
      const snapshot = buildUserMapSettingsPayload({
        basemap: this.basemap,
        is3D: this.is3D,
        exaggeration: this.exaggeration,
        layers: this.layers,
        showAllRoutes: this.showAllRoutesPreference,
        planningRouteColor: this.planningRouteColor,
        displayRouteColor: this.displayRouteColor,
      });
      void saveUserMapSettings(snapshot, controller.signal);
    }, delayMs);
  }

  setBasemap(id: string) {
    if (this.basemap === id) return;
    this.basemap = id;
    this.scheduleSettingsSave(120);
  }

  setIs3D(next: boolean) {
    if (this.is3D === next) return;
    this.is3D = next;
    this.scheduleSettingsSave(120);
  }

  setExaggeration(value: number) {
    const clamped = Math.max(0, Math.min(3, Math.round(value * 10) / 10));
    if (this.exaggeration === clamped) return;
    this.exaggeration = clamped;
    this.scheduleSettingsSave(300);
  }

  setLayer(key: keyof MapLayersState, visible: boolean) {
    if (this.layers[key] === visible) return;
    this.layers[key] = visible;
    this.scheduleSettingsSave(120);
  }

  setShowAllRoutesPreference(enabled: boolean) {
    if (this.showAllRoutesPreference === enabled) return;
    this.showAllRoutesPreference = enabled;
    this.scheduleSettingsSave(120);
  }

  setPlanningRouteColor(rawColor: string) {
    const color = sanitizeHexColor(rawColor, DEFAULT_PLANNING_ROUTE_COLOR);
    if (this.planningRouteColor === color) return;
    this.planningRouteColor = color;
    this.scheduleSettingsSave(180);
  }

  setDisplayRouteColor(rawColor: string) {
    const color = sanitizeHexColor(rawColor, DEFAULT_DISPLAY_ROUTE_COLOR);
    if (this.displayRouteColor === color) return;
    this.displayRouteColor = color;
    this.scheduleSettingsSave(180);
  }

  async loadRecentSearches(userId: string) {
    if (this.demoMode || this.recentLoadedForUserId === userId) return;
    this.recentLoadedForUserId = userId;
    await this.refreshRecentSearches();
  }

  async refreshRecentSearches() {
    if (this.demoMode) return;
    const userId = this.recentLoadedForUserId ?? this.hydratedForUserId;
    if (!userId) return;
    try {
      const items = await listRecentPlaces();
      if (this.hydratedForUserId === userId) {
        this.recentSearches = items.slice(0, MAX_RECENT_SEARCHES);
      }
    } catch (err) {
      console.error("Błąd odświeżania ostatnich wyszukiwań:", err);
    }
  }

  recordRecentSearch(place: PlaceResult) {
    if (this.demoMode) return;
    this.recentSearches = [
      place,
      ...this.recentSearches.filter((item) => item.id !== place.id),
    ].slice(0, MAX_RECENT_SEARCHES);
    void recordRecentPlace(place);
  }

  removeRecentSearch(placeId: string) {
    if (this.demoMode) return;
    this.recentSearches = this.recentSearches.filter((item) => item.id !== placeId);
    void deleteRecentPlace(placeId);
  }

  clearRecentSearches() {
    if (this.demoMode || this.recentSearches.length === 0) return;
    this.recentSearches = [];
    void clearRecentPlaces();
  }

  reset() {
    for (const timer of [this.saveTimer, this.mapConfigRefreshTimer, this.recentRefreshTimer, this.userSettingsRefreshTimer]) {
      if (timer !== null) clearTimeout(timer);
    }
    this.saveTimer = this.mapConfigRefreshTimer = this.recentRefreshTimer = this.userSettingsRefreshTimer = null;
    this.saveAbort?.abort();
    this.saveAbort = null;
    this.hydratedForUserId = null;
    this.recentLoadedForUserId = null;
    this.demoMode = false;
    this.demoMapConfig = null;
    this.basemap = DEFAULT_BASEMAP;
    this.exaggeration = DEFAULT_EXAGGERATION;
    this.is3D = true;
    this.pitch = 45;
    this.bearing = 0;
    this.layers = defaultMapLayers();
    this.showAllRoutesPreference = false;
    this.planningRouteColor = DEFAULT_PLANNING_ROUTE_COLOR;
    this.displayRouteColor = DEFAULT_DISPLAY_ROUTE_COLOR;
    this.recentSearches = [];
    this.mapConfig = null;
    this.isDrawing = false;
    this.selectedPlace = null;
  }

  async searchPlacesQuery(
    query: string,
    limit = 8,
    signal?: AbortSignal,
  ): Promise<PlaceSearchResponse> {
    return searchPlaces(query, limit, signal);
  }

  async loadMapConfig(options?: { demo?: boolean; staticConfig?: MapConfig }) {
    if (options?.demo || this.demoMode) {
      const staticConfig = options?.staticConfig ?? this.demoMapConfig;
      if (staticConfig) {
        this.hydrateForDemo(staticConfig);
      }
      return;
    }
    try {
      const loaded = await fetchMapConfig();
      if (loaded) {
        this.applyMapConfig(loaded);
      }
    } catch (err) {
      console.error("Nie udało się pobrać konfiguracji mapy:", err);
    }
  }
}

export const mapState = new MapState();
