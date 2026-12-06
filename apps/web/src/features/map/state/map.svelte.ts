import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import type {
  BasemapProvider,
  MapConfig,
  MapLayersState,
} from "@/shared/geo/mapTypes";
import {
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

export type { BasemapProvider, MapConfig, MapLayersState };

interface MapCameraActions {
  zoomIn: () => void;
  zoomOut: () => void;
  resetNorth: () => void;
  flyTo: (lon: number, lat: number, zoom?: number) => void;
}

const MAX_RECENT_SEARCHES = 8;

const DEFAULT_BASEMAP = "freemap";
const DEFAULT_EXAGGERATION = 1.3;

function defaultLayers(): MapLayersState {
  return {
    trailsVector: true,
    trailsHiking: false,
    hillshade: true,
    route: true,
    photos: true,
  };
}

class MapState {
  basemap = $state(DEFAULT_BASEMAP);
  exaggeration = $state(DEFAULT_EXAGGERATION);
  is3D = $state(true);
  isDrawing = $state(false);
  bearing = $state(0);
  pitch = $state(45);
  selectedPlace = $state<PlaceResult | null>(null);
  layers = $state<MapLayersState>(defaultLayers());
  showAllRoutesPreference = $state(false);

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

  constructor() {
    subscribeRealtime((frame) => this.handleRealtimeFrame(frame));
  }

  private handleRealtimeFrame(frame: RealtimeFrame) {
    if (!this.hydratedForUserId) return;

    if (frame.type === "map_config_changed") {
      if (this.mapConfigRefreshTimer !== null) {
        clearTimeout(this.mapConfigRefreshTimer);
      }
      this.mapConfigRefreshTimer = setTimeout(() => {
        this.mapConfigRefreshTimer = null;
        void this.loadMapConfig();
      }, 250);
      return;
    }

    if (frame.type === "recent_places_changed") {
      if (this.recentRefreshTimer !== null) {
        clearTimeout(this.recentRefreshTimer);
      }
      this.recentRefreshTimer = setTimeout(() => {
        this.recentRefreshTimer = null;
        void this.refreshRecentSearches();
      }, 250);
      return;
    }

    if (frame.type === "reconnected" || frame.type === "resync") {
      void this.loadMapConfig();
      void this.refreshRecentSearches();
    }
  }

  registerCameraActions(actions: MapCameraActions | null) {
    this.cameraActions = actions;
  }

  zoomIn() {
    this.cameraActions?.zoomIn();
  }

  zoomOut() {
    this.cameraActions?.zoomOut();
  }

  resetNorth() {
    this.cameraActions?.resetNorth();
  }

  flyTo(lon: number, lat: number, zoom = 13) {
    this.cameraActions?.flyTo(lon, lat, zoom);
  }

  triggerFitRoute() {
    this.fitRouteTrigger++;
  }

  hydrateFromUserSettings(userId: string, settings?: UserMapSettings | null) {
    this.hydratedForUserId = userId;
    if (!settings) return;

    if (settings.basemap) {
      this.basemap = settings.basemap;
    }
    this.is3D = settings.is_3d;
    this.pitch = settings.is_3d ? 45 : 0;
    this.exaggeration = Number.isFinite(settings.exaggeration)
      ? Math.max(0, Math.min(3, Math.round(settings.exaggeration * 10) / 10))
      : DEFAULT_EXAGGERATION;
    this.layers = {
      trailsVector: settings.layers.trails_vector,
      trailsHiking: settings.layers.trails_hiking,
      hillshade: settings.layers.hillshade,
      route: settings.layers.route,
      photos: settings.layers.photos ?? true,
    };
    this.showAllRoutesPreference = settings.layers.show_all_routes;
  }

  private buildSettingsSnapshot(): UserMapSettings {
    return {
      basemap: this.basemap,
      is_3d: this.is3D,
      exaggeration: this.exaggeration,
      layers: {
        trails_vector: this.layers.trailsVector,
        trails_hiking: this.layers.trailsHiking,
        hillshade: this.layers.hillshade,
        route: this.layers.route,
        photos: this.layers.photos,
        show_all_routes: this.showAllRoutesPreference,
      },
    };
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
      const snapshot = this.buildSettingsSnapshot();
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

  async loadRecentSearches(userId: string) {
    if (this.recentLoadedForUserId === userId) return;
    this.recentLoadedForUserId = userId;
    await this.refreshRecentSearches();
  }

  async refreshRecentSearches() {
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
    const next = [
      place,
      ...this.recentSearches.filter((item) => item.id !== place.id),
    ].slice(0, MAX_RECENT_SEARCHES);
    this.recentSearches = next;
    void recordRecentPlace(place);
  }

  removeRecentSearch(placeId: string) {
    this.recentSearches = this.recentSearches.filter(
      (item) => item.id !== placeId,
    );
    void deleteRecentPlace(placeId);
  }

  clearRecentSearches() {
    if (this.recentSearches.length === 0) return;
    this.recentSearches = [];
    void clearRecentPlaces();
  }

  reset() {
    if (this.saveTimer !== null) {
      clearTimeout(this.saveTimer);
      this.saveTimer = null;
    }
    if (this.mapConfigRefreshTimer !== null) {
      clearTimeout(this.mapConfigRefreshTimer);
      this.mapConfigRefreshTimer = null;
    }
    if (this.recentRefreshTimer !== null) {
      clearTimeout(this.recentRefreshTimer);
      this.recentRefreshTimer = null;
    }
    this.saveAbort?.abort();
    this.saveAbort = null;
    this.hydratedForUserId = null;
    this.recentLoadedForUserId = null;
    this.basemap = DEFAULT_BASEMAP;
    this.exaggeration = DEFAULT_EXAGGERATION;
    this.is3D = true;
    this.pitch = 45;
    this.bearing = 0;
    this.layers = defaultLayers();
    this.showAllRoutesPreference = false;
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

  async loadMapConfig() {
    try {
      this.mapConfig = await fetchMapConfig();

      if (this.mapConfig) {
        const currentValid = this.mapConfig.basemaps.some(
          (b) => b.id === this.basemap && b.enabled,
        );
        if (!currentValid) {
          const firstEnabled = this.mapConfig.basemaps.find((b) => b.enabled);
          if (firstEnabled) this.basemap = firstEnabled.id;
        }
      }
    } catch (err) {
      console.error("Nie udało się pobrać konfiguracji mapy:", err);
    }
  }
}

export const mapState = new MapState();
