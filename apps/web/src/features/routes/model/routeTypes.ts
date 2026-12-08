import type { ElevationSample } from "@/shared/geo/elevation";
import type { StudioConfig } from "@/features/studio/model/studioTypes";

export type { ElevationSample };

export type RouteAccessRole = "owner" | "editor" | "viewer";
export type RouteSharePermission = "editor" | "viewer";

export interface RouteSummary {
  id: string;
  name: string;
  distance_km: number;
  created_at: string;
  ascent_m?: number | null;
  tags: string[];
  planned_for_print: boolean;
  exclude_from_stats: boolean;
  print_count: number;
  thumbnail_path?: string | null;
  trip_date?: string | null;
  access_role: RouteAccessRole;
  owner_username: string;
  owner_display_name: string;
  shared_with_count: number;
}

export interface SavedRoute extends RouteSummary {
  waypoints: [number, number][];
  route_coords: [number, number][];
  elevation_profile?: ElevationSample[] | null;
  studio_config?: StudioConfig | null;
  source?: "gpx" | "routed" | string | null;
  track_timestamps?: (number | null)[] | null;
}

export interface RouteGeometrySummary {
  id: string;
  name: string;
  distance_km: number;
  ascent_m?: number | null;
  tags: string[];
  planned_for_print: boolean;
  print_count: number;
  coords: [number, number][];
  access_role: RouteAccessRole;
}

export interface RoutePrintEntry {
  id: string;
  route_id: string;
  label: string;
  mode: "inlay" | "multicolor" | string;
  preset_name?: string | null;
  dimensions_mm?: string | null;
  notes: string;
  studio_config?: StudioConfig | null;
  printed_at: string;
}

export interface CreateRoutePrintPayload {
  label: string;
  mode?: "inlay" | "multicolor";
  preset_name?: string | null;
  dimensions_mm?: string | null;
  notes?: string;
  studio_config?: StudioConfig | null;
  printed_at?: string;
  clear_planned?: boolean;
}

export interface RouteShareEntry {
  user_id: string;
  username: string;
  display_name: string;
  permission: RouteSharePermission;
  created_at: string;
}

export interface UpdateRouteMetaPatch {
  name?: string;
  tags?: string[];
  planned_for_print?: boolean;
  trip_date?: string | null;
}
