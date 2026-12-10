import type { UserMapSettings } from "@/features/auth/api/authApi";
import type { MapLayersState } from "@/shared/geo/mapTypes";
import {
  DEFAULT_DISPLAY_ROUTE_COLOR,
  DEFAULT_PLANNING_ROUTE_COLOR,
  sanitizeHexColor,
} from "@/shared/geo/routeColors";

export const DEFAULT_BASEMAP = "freemap";
export const DEFAULT_EXAGGERATION = 1.3;

export function defaultMapLayers(): MapLayersState {
  return {
    trailsVector: true,
    trailsHiking: false,
    hillshade: true,
    route: true,
    photos: true,
  };
}

export interface NormalizedUserMapSettings {
  basemap: string | null;
  is3D: boolean;
  exaggeration: number;
  layers: MapLayersState;
  showAllRoutes: boolean;
  planningRouteColor: string;
  displayRouteColor: string;
}

export function normalizeUserMapSettings(
  settings: UserMapSettings,
): NormalizedUserMapSettings {
  return {
    basemap: settings.basemap,
    is3D: settings.is_3d,
    exaggeration: Number.isFinite(settings.exaggeration)
      ? Math.max(0, Math.min(3, Math.round(settings.exaggeration * 10) / 10))
      : DEFAULT_EXAGGERATION,
    layers: {
      trailsVector: settings.layers.trails_vector,
      trailsHiking: settings.layers.trails_hiking,
      hillshade: settings.layers.hillshade,
      route: settings.layers.route,
      photos: settings.layers.photos ?? true,
    },
    showAllRoutes: settings.layers.show_all_routes,
    planningRouteColor: sanitizeHexColor(
      settings.planning_route_color,
      DEFAULT_PLANNING_ROUTE_COLOR,
    ),
    displayRouteColor: sanitizeHexColor(
      settings.display_route_color,
      DEFAULT_DISPLAY_ROUTE_COLOR,
    ),
  };
}

export function buildUserMapSettingsPayload(input: {
  basemap: string;
  is3D: boolean;
  exaggeration: number;
  layers: MapLayersState;
  showAllRoutes: boolean;
  planningRouteColor: string;
  displayRouteColor: string;
}): UserMapSettings {
  return {
    basemap: input.basemap,
    is_3d: input.is3D,
    exaggeration: input.exaggeration,
    layers: {
      trails_vector: input.layers.trailsVector,
      trails_hiking: input.layers.trailsHiking,
      hillshade: input.layers.hillshade,
      route: input.layers.route,
      photos: input.layers.photos,
      show_all_routes: input.showAllRoutes,
    },
    planning_route_color: sanitizeHexColor(
      input.planningRouteColor,
      DEFAULT_PLANNING_ROUTE_COLOR,
    ),
    display_route_color: sanitizeHexColor(
      input.displayRouteColor,
      DEFAULT_DISPLAY_ROUTE_COLOR,
    ),
  };
}
