import { apiFetch, apiJson, assertApiOk } from "@/shared/api/apiClient";
import type { ElevationSample } from "@/shared/geo/elevation";
import type {
  DemSourceUsed,
  StudioConfig,
} from "@/features/studio/model/studioTypes";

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
  print_count: number;
  thumbnail_path?: string | null;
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

type RouteSummaryDto = Omit<RouteSummary, "access_role"> & {
  access_role: string;
};
type SavedRouteDto = RouteSummaryDto & {
  waypoints: [number, number][];
  route_coords: [number, number][];
  elevation_profile?: ElevationSample[] | null;
  studio_config?: StudioConfig | null;
  source?: string | null;
};
type RouteGeometryDto = Omit<RouteGeometrySummary, "access_role"> & {
  access_role: string;
};
type RoutePrintDto = RoutePrintEntry;
type RouteShareDto = Omit<RouteShareEntry, "permission"> & {
  permission: string;
};

function parseAccessRole(raw: string): RouteAccessRole {
  return raw === "editor" || raw === "viewer" ? raw : "owner";
}

function mapRouteSummaryFromDto(dto: RouteSummaryDto): RouteSummary {
  return {
    ...dto,
    ascent_m: dto.ascent_m ?? null,
    tags: Array.isArray(dto.tags) ? dto.tags : [],
    planned_for_print: Boolean(dto.planned_for_print),
    print_count: dto.print_count ?? 0,
    thumbnail_path: dto.thumbnail_path ?? null,
    access_role: parseAccessRole(dto.access_role),
    shared_with_count: dto.shared_with_count ?? 0,
  };
}

function mapSavedRouteFromDto(dto: SavedRouteDto): SavedRoute {
  return {
    ...mapRouteSummaryFromDto(dto),
    waypoints: dto.waypoints ?? [],
    route_coords: dto.route_coords ?? [],
    elevation_profile: dto.elevation_profile ?? null,
    studio_config: dto.studio_config ?? null,
    source: dto.source ?? null,
  };
}

function mapRouteGeometryFromDto(dto: RouteGeometryDto): RouteGeometrySummary {
  return {
    ...dto,
    ascent_m: dto.ascent_m ?? null,
    tags: Array.isArray(dto.tags) ? dto.tags : [],
    planned_for_print: Boolean(dto.planned_for_print),
    print_count: dto.print_count ?? 0,
    coords: dto.coords ?? [],
    access_role: parseAccessRole(dto.access_role),
  };
}

function mapRoutePrintFromDto(dto: RoutePrintDto): RoutePrintEntry {
  return {
    ...dto,
    preset_name: dto.preset_name ?? null,
    dimensions_mm: dto.dimensions_mm ?? null,
    notes: dto.notes ?? "",
    studio_config: dto.studio_config ?? null,
  };
}

function mapRouteShareFromDto(dto: RouteShareDto): RouteShareEntry {
  return {
    ...dto,
    permission: dto.permission === "viewer" ? "viewer" : "editor",
  };
}

export async function listSavedRoutes(): Promise<RouteSummary[]> {
  const dtos = await apiJson<RouteSummaryDto[]>("/routes");
  return dtos.map(mapRouteSummaryFromDto);
}

export async function listRouteGeometries(): Promise<RouteGeometrySummary[]> {
  const dtos = await apiJson<RouteGeometryDto[]>("/routes/geometries");
  return dtos.map(mapRouteGeometryFromDto);
}

export async function getSavedRoute(id: string): Promise<SavedRoute> {
  const dto = await apiJson<SavedRouteDto>(`/routes/${id}`);
  return mapSavedRouteFromDto(dto);
}

export async function createSavedRoute(payload: {
  name: string;
  distance_km: number;
  waypoints: [number, number][];
  route_coords: [number, number][];
  elevation_profile: ElevationSample[] | null;
  source?: "gpx" | "routed";
  tags?: string[];
  planned_for_print?: boolean;
}): Promise<RouteSummary> {
  const dto = await apiJson<RouteSummaryDto>("/routes", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return mapRouteSummaryFromDto(dto);
}

export async function copySavedRoute(
  id: string,
  name?: string,
): Promise<RouteSummary> {
  const dto = await apiJson<RouteSummaryDto>(`/routes/${id}/copy`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(name ? { name } : {}),
  });
  return mapRouteSummaryFromDto(dto);
}

export async function updateSavedRouteGeometry(
  id: string,
  payload: {
    distance_km: number;
    waypoints: [number, number][];
    route_coords: [number, number][];
    elevation_profile: ElevationSample[] | null;
    source?: "gpx" | "routed";
  },
): Promise<SavedRoute> {
  const dto = await apiJson<SavedRouteDto>(`/routes/${id}`, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return mapSavedRouteFromDto(dto);
}

export async function refreshSavedRouteElevation(id: string): Promise<{
  route: SavedRoute;
  demSource: DemSourceUsed | null;
}> {
  const res = await assertApiOk(
    await apiFetch(`/routes/${id}/elevation/refresh`, { method: "POST" }),
  );
  const rawHeader = res.headers.get("X-Dem-Source");
  const demSource: DemSourceUsed | null =
    rawHeader === "gugik" || rawHeader === "hybrid" || rawHeader === "terrarium"
      ? rawHeader
      : null;
  const dto = (await res.json()) as SavedRouteDto;
  return { route: mapSavedRouteFromDto(dto), demSource };
}

export async function deleteSavedRoute(id: string): Promise<void> {
  await assertApiOk(await apiFetch(`/routes/${id}`, { method: "DELETE" }));
}

export async function updateSavedRouteMeta(
  id: string,
  patch: { name?: string; tags?: string[]; planned_for_print?: boolean },
): Promise<RouteSummary> {
  const dto = await apiJson<RouteSummaryDto>(`/routes/${id}`, {
    method: "PATCH",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(patch),
  });
  return mapRouteSummaryFromDto(dto);
}

export async function renameSavedRoute(
  id: string,
  name: string,
): Promise<RouteSummary> {
  return updateSavedRouteMeta(id, { name });
}

export async function listRoutePrints(
  routeId: string,
): Promise<RoutePrintEntry[]> {
  const dtos = await apiJson<RoutePrintDto[]>(`/routes/${routeId}/prints`);
  return dtos.map(mapRoutePrintFromDto);
}

export async function createRoutePrint(
  routeId: string,
  payload: CreateRoutePrintPayload,
): Promise<RoutePrintEntry> {
  const dto = await apiJson<RoutePrintDto>(`/routes/${routeId}/prints`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return mapRoutePrintFromDto(dto);
}

export async function deleteRoutePrint(
  routeId: string,
  printId: string,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/routes/${routeId}/prints/${printId}`, {
      method: "DELETE",
    }),
  );
}

export async function saveRouteStudioConfig(
  id: string,
  config: StudioConfig,
  signal?: AbortSignal,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/routes/${id}/studio-config`, {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(config),
      signal,
    }),
  );
}

export async function listRouteShares(
  routeId: string,
): Promise<RouteShareEntry[]> {
  const dtos = await apiJson<RouteShareDto[]>(`/routes/${routeId}/shares`);
  return dtos.map(mapRouteShareFromDto);
}

export async function upsertRouteShare(
  routeId: string,
  userId: string,
  permission: RouteSharePermission,
): Promise<RouteShareEntry> {
  const dto = await apiJson<RouteShareDto>(`/routes/${routeId}/shares`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ user_id: userId, permission }),
  });
  return mapRouteShareFromDto(dto);
}

export async function deleteRouteShare(
  routeId: string,
  targetUserId: string,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/routes/${routeId}/shares/${targetUserId}`, {
      method: "DELETE",
    }),
  );
}

export async function leaveSharedRoute(routeId: string): Promise<void> {
  await assertApiOk(
    await apiFetch(`/routes/${routeId}/shares/me`, { method: "DELETE" }),
  );
}
