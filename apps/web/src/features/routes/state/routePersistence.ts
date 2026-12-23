import { demoStore } from "@/features/demo/state/demoStore.svelte";
import { mapState } from "@/features/map/state/map.svelte";
import type { DemSourceUsed } from "@/features/studio/model/studioTypes";
import {
  createSavedRoute as saveRoute,
  getSavedRoute,
  refreshSavedRouteElevation,
  setRouteStatsExclusion,
  updateSavedRouteGeometry,
  type RouteSummary,
} from "../api/routesApi";
import type { RouteCollectionState } from "./routeCollection.svelte";
import type { RouteEditorState } from "./routeEditor.svelte";
import type { RouteProfileState } from "./routeProfile.svelte";

export interface RoutePersistenceDeps {
  editor: RouteEditorState;
  profile: RouteProfileState;
  collection: RouteCollectionState;
  setError: (msg: string) => void;
}

export async function persistNewRoute(
  deps: RoutePersistenceDeps,
  name: string,
): Promise<void> {
  const { editor, profile, collection, setError } = deps;
  if (editor.routeCoords.length < 2 || editor.isRouting || editor.isSaving) {
    return;
  }
  const routeCoords = editor.routeCoords;
  const waypoints = editor.waypoints;
  editor.isSaving = true;
  try {
    const isGpxTrack = editor.isGpxTrack;
    if (demoStore.isDemoActive) {
      const saved = demoStore.saveGuestRoute({
        name: name.trim() || "Trasa bez nazwy",
        waypoints,
        route_coords: routeCoords,
        distance_km: editor.distanceKm,
        elevation_profile: profile.elevationProfile,
        source: isGpxTrack ? "gpx" : "routed",
        track_timestamps: editor.trackTimestamps,
      });
      if (editor.routeCoords === routeCoords && editor.waypoints === waypoints) {
        editor.activeRouteId = saved.id;
        editor.activeRouteAccessRole = "owner";
        editor.activeRouteOwnerName = "Lokalna";
        editor.pendingTripDate = null;
        editor.clearEditSession();
      }
      await collection.refreshSavedRoutes(setError);
      return;
    }
    const saved = await saveRoute({
      name: name.trim() || "Trasa bez nazwy",
      waypoints,
      route_coords: routeCoords,
      distance_km: editor.distanceKm,
      // Let the server compute authoritative GUGiK NMT 1 m elevation for planned routes;
      // preserve embedded GPX elevation profiles when saving imported GPX tracks.
      elevation_profile: isGpxTrack ? profile.elevationProfile : null,
      source: isGpxTrack ? "gpx" : "routed",
      track_timestamps: editor.trackTimestamps,
      trip_date: editor.pendingTripDate,
    });
    if (editor.routeCoords === routeCoords && editor.waypoints === waypoints) {
      editor.activeRouteId = saved.id;
      editor.pendingTripDate = null;
      editor.clearEditSession();
      if (!isGpxTrack) {
        try {
          const hydrated = await getSavedRoute(saved.id);
          if (editor.activeRouteId === saved.id) {
            profile.setElevationFromProfile(
              hydrated.elevation_profile ?? null,
              hydrated.ascent_m ?? null,
            );
          }
        } catch {
          // Keep the preview elevation profile if hydration fails transiently.
        }
      }
    }
    await collection.refreshSavedRoutes(setError);
  } catch (error) {
    console.error("Błąd zapisu trasy:", error);
    setError(
      error instanceof Error ? error.message : "Nie udało się zapisać trasy",
    );
  } finally {
    editor.isSaving = false;
  }
}

export async function persistEditedRoute(
  deps: RoutePersistenceDeps,
): Promise<boolean> {
  const { editor, profile, collection, setError } = deps;
  const id = editor.editingRouteId;
  if (
    !id ||
    editor.routeCoords.length < 2 ||
    editor.isRouting ||
    editor.isSaving
  ) {
    return false;
  }
  editor.isSaving = true;
  try {
    if (demoStore.isDemoActive) {
      const updated = demoStore.updateGuestRoute(id, {
        waypoints: editor.waypoints,
        route_coords: editor.routeCoords,
        distance_km: editor.distanceKm,
        elevation_profile: profile.elevationProfile,
        source: editor.isGpxTrack ? "gpx" : "routed",
        track_timestamps: editor.trackTimestamps,
      });
      if (!updated) return false;
      editor.clearEditSession();
      mapState.isDrawing = false;
      await collection.refreshSavedRoutes(setError);
      return true;
    }
    const updated = await updateSavedRouteGeometry(id, {
      waypoints: editor.waypoints,
      route_coords: editor.routeCoords,
      distance_km: editor.distanceKm,
      // Recompute authoritative GUGiK NMT 1 m elevation when saving edited planned routes.
      elevation_profile: editor.isGpxTrack ? profile.elevationProfile : null,
      source: editor.isGpxTrack ? "gpx" : "routed",
      track_timestamps: editor.trackTimestamps,
    });
    editor.waypoints = updated.waypoints;
    editor.routeCoords = updated.route_coords;
    editor.trackTimestamps = updated.track_timestamps ?? null;
    editor.distanceKm = updated.distance_km;
    profile.setElevationFromProfile(
      updated.elevation_profile ?? null,
      updated.ascent_m ?? null,
    );
    editor.activeStudioConfig =
      updated.studio_config ?? editor.activeStudioConfig;
    editor.clearEditSession();
    mapState.isDrawing = false;
    await collection.refreshSavedRoutes(setError);
    return true;
  } catch (error) {
    console.error("Błąd aktualizacji trasy:", error);
    setError(
      error instanceof Error
        ? error.message
        : "Nie udało się zapisać zmian trasy",
    );
    return false;
  } finally {
    editor.isSaving = false;
  }
}

export interface LoadRouteOptions {
  fitBounds?: boolean;
  preserveEditMode?: boolean;
  silent?: boolean;
}

export async function loadRouteIntoEditor(
  deps: RoutePersistenceDeps,
  id: string,
  options: LoadRouteOptions = {},
): Promise<boolean> {
  const { editor, profile, setError } = deps;
  const keepEditing =
    Boolean(options.preserveEditMode) && editor.editingRouteId === id;
  try {
    let route;
    let demoProfilePlaces = null;
    if (demoStore.isDemoActive) {
      const loaded = await demoStore.loadRouteById(id);
      if (!loaded) {
        throw new Error("Nie znaleziono trasy w trybie demo");
      }
      route = loaded.route;
      demoProfilePlaces = loaded.profilePlaces;
    } else {
      route = await getSavedRoute(id);
    }
    if (options.silent && editor.activeRouteId !== id) {
      return false;
    }
    editor.cancelRouting();
    if (!keepEditing) {
      editor.clearEditSession();
    }
    editor.isGpxTrack = route.source === "gpx";
    editor.waypoints = route.waypoints;
    editor.routeCoords = route.route_coords;
    editor.trackTimestamps = route.track_timestamps ?? null;
    editor.pendingTripDate = null;
    editor.distanceKm = route.distance_km;
    profile.setElevationFromProfile(
      route.elevation_profile ?? null,
      route.ascent_m ?? null,
    );
    if (demoProfilePlaces !== null) {
      profile.routeProfilePlaces = demoProfilePlaces;
    }
    editor.activeRouteId = route.id;
    editor.activeRouteAccessRole = route.access_role ?? "owner";
    editor.activeRouteOwnerName =
      route.owner_display_name || route.owner_username || "";
    editor.activeStudioConfig = route.studio_config ?? null;
    if (keepEditing) {
      editor.captureEditBaseline();
    }
    if (options.fitBounds !== false) {
      mapState.triggerFitRoute();
    }
    return true;
  } catch (error) {
    console.error("Błąd wczytywania trasy:", error);
    if (!options.silent) {
      setError(
        error instanceof Error ? error.message : "Nie udało się wczytać trasy",
      );
    }
    return false;
  }
}

export async function refreshRouteElevation(
  deps: RoutePersistenceDeps,
): Promise<DemSourceUsed | null> {
  const { editor, profile, collection, setError } = deps;
  const id = editor.activeRouteId;
  if (
    !id ||
    !editor.canEditActiveRoute ||
    editor.isRefreshingElevation ||
    editor.isRouting ||
    editor.isSaving
  ) {
    return null;
  }
  editor.isRefreshingElevation = true;
  try {
    const { route, demSource } = await refreshSavedRouteElevation(id);
    if (editor.activeRouteId === id) {
      profile.setElevationFromProfile(
        route.elevation_profile ?? null,
        route.ascent_m ?? null,
      );
    }
    collection.savedRoutes = collection.savedRoutes.map((item) =>
      item.id === id ? { ...item, ascent_m: route.ascent_m } : item,
    );
    collection.allRouteGeometries = collection.allRouteGeometries.map((item) =>
      item.id === id ? { ...item, ascent_m: route.ascent_m } : item,
    );
    return demSource;
  } catch (err) {
    console.error("Błąd odświeżania profilu wysokościowego:", err);
    setError(
      err instanceof Error
        ? err.message
        : "Nie udało się odświeżyć profilu wysokościowego",
    );
    return null;
  } finally {
    editor.isRefreshingElevation = false;
  }
}

export async function updateRouteStatsExclusion(
  deps: RoutePersistenceDeps,
  id: string,
  excludeFromStats: boolean,
): Promise<RouteSummary | null> {
  const { collection, setError } = deps;
  try {
    const updated = await setRouteStatsExclusion(id, excludeFromStats);
    collection.savedRoutes = collection.savedRoutes.map((item) =>
      item.id === id ? updated : item,
    );
    return updated;
  } catch (err) {
    console.error("Błąd aktualizacji ustawienia statystyk trasy:", err);
    setError(
      err instanceof Error
        ? err.message
        : "Nie udało się zaktualizować ustawienia statystyk trasy",
    );
    return null;
  }
}
