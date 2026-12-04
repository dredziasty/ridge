import { apiFetch, apiJson, assertApiOk } from "@/shared/api/apiClient";
import { decodeDemBuffer } from "./demDecoder";
import type {
  ColorOptions,
  DemCropQuery,
  DemSourceMode,
  InlayOptions,
  MaterialPalette,
  RouteDemData,
  RoutePlacesResponse,
} from "../model/studioTypes";

interface RoutePlaceDto {
  id: string;
  name: string;
  kind: string;
  elevation_m?: number | null;
  lon: number;
  lat: number;
  x_m: number;
  y_m: number;
  distance_to_route_m: number;
  on_route: boolean;
  importance: number;
}

interface RoutePlacesResponseDto {
  items: RoutePlaceDto[];
  indexed: boolean;
}

function mapRoutePlacesFromDto(
  dto: RoutePlacesResponseDto,
): RoutePlacesResponse {
  return {
    items: dto.items.map((item) => ({
      id: item.id,
      name: item.name,
      kind: item.kind,
      elevation_m: item.elevation_m ?? null,
      lon: item.lon,
      lat: item.lat,
      x_m: item.x_m,
      y_m: item.y_m,
      distance_to_route_m: item.distance_to_route_m,
      on_route: Boolean(item.on_route),
      importance: item.importance,
    })),
    indexed: Boolean(dto.indexed),
  };
}

function demSourceSuffix(demSource?: DemSourceMode): string {
  return demSource ? `?dem_source=${encodeURIComponent(demSource)}` : "";
}

async function readDownloadResponse(
  res: Response,
  fallbackFilename: string,
): Promise<{ blob: Blob; filename: string }> {
  await assertApiOk(res);
  const disposition = res.headers.get("Content-Disposition") ?? "";
  const match = disposition.match(/filename="([^"]+)"/);
  return {
    blob: await res.blob(),
    filename: match?.[1] ?? fallbackFilename,
  };
}

export async function fetchRouteDem(
  id: string,
  crop: DemCropQuery,
  maxGrid = 220,
  signal?: AbortSignal,
  demSource?: DemSourceMode,
): Promise<RouteDemData> {
  const params = new URLSearchParams({
    margin_pct: String(crop.marginPct),
    rotation_deg: String(crop.rotationDeg),
    offset_x_pct: String(crop.offsetXPct),
    offset_y_pct: String(crop.offsetYPct),
    square_crop: String(crop.squareCrop),
    max_grid: String(maxGrid),
  });
  if (demSource) {
    params.set("dem_source", demSource);
  }
  const res = await assertApiOk(
    await apiFetch(`/routes/${id}/dem?${params}`, { signal }),
  );

  const buffer = await res.arrayBuffer();
  return decodeDemBuffer(buffer, res.headers.get("X-Dem-Source"));
}

export async function fetchRoutePlaces(
  id: string,
  crop: DemCropQuery,
  limit = 15,
  signal?: AbortSignal,
): Promise<RoutePlacesResponse> {
  const params = new URLSearchParams({
    margin_pct: String(crop.marginPct),
    rotation_deg: String(crop.rotationDeg),
    offset_x_pct: String(crop.offsetXPct),
    offset_y_pct: String(crop.offsetYPct),
    square_crop: String(crop.squareCrop),
    limit: String(limit),
  });
  const dto = await apiJson<RoutePlacesResponseDto>(
    `/routes/${id}/places?${params}`,
    { signal },
  );
  return mapRoutePlacesFromDto(dto);
}

export async function exportSavedRoute3mf(
  id: string,
  options: InlayOptions,
  colors: ColorOptions,
  palette: MaterialPalette,
  demSource?: DemSourceMode,
): Promise<{ blob: Blob; filename: string }> {
  const res = await apiFetch(`/routes/${id}/3mf${demSourceSuffix(demSource)}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ options, colors, palette }),
  });
  return readDownloadResponse(res, `ridge-${id.slice(0, 8)}-mapa.3mf`);
}

export async function exportSavedRouteInlayPart(
  id: string,
  part: "base" | "insert",
  options: InlayOptions,
  demSource?: DemSourceMode,
): Promise<{ blob: Blob; filename: string }> {
  const res = await apiFetch(
    `/routes/${id}/inlay/${part}${demSourceSuffix(demSource)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(options),
    },
  );
  const suffix = part === "base" ? "mapa" : "trasa";
  return readDownloadResponse(res, `ridge-${id.slice(0, 8)}-${suffix}.stl`);
}

export async function exportSavedRouteBundle(
  id: string,
  multicolor: boolean,
  options: InlayOptions,
  colors: ColorOptions,
  palette: MaterialPalette,
  demSource?: DemSourceMode,
): Promise<{ blob: Blob; filename: string }> {
  const res = await apiFetch(
    `/routes/${id}/bundle${demSourceSuffix(demSource)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ multicolor, options, colors, palette }),
    },
  );
  return readDownloadResponse(res, `ridge-${id.slice(0, 8)}-ridge.zip`);
}

export async function exportToleranceTestStl(
  options: InlayOptions,
): Promise<{ blob: Blob; filename: string }> {
  const res = await apiFetch("/studio/tolerance-test", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(options),
  });
  return readDownloadResponse(res, "ridge-test-pasowania-25x25.stl");
}
