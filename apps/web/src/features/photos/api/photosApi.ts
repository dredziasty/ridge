import {
  API_URL,
  apiFetch,
  apiJson,
  assertApiOk,
} from "@/shared/api/apiClient";
import type {
  MatchPhotosResult,
  PhotoLocationSource,
  PhotoProcessingStatus,
  RoutePhoto,
  RoutePhotoCount,
} from "../model/photoTypes";

interface RoutePhotoDto {
  id: string;
  route_id: string;
  uploaded_by?: string | null;
  uploader_display_name?: string;
  original_filename?: string;
  status?: string;
  processing_error?: string | null;
  width: number;
  height: number;
  size_bytes: number;
  taken_at?: string | null;
  lon?: number | null;
  lat?: number | null;
  location_source: string;
  url?: string | null;
  thumb_url?: string | null;
  original_url?: string | null;
  original_size_bytes?: number | null;
  original_mime?: string | null;
  created_at: string;
}

interface MatchPhotosDto {
  matched_count: number;
  photos: RoutePhotoDto[];
}

interface RoutePhotoCountDto {
  route_id: string;
  count: number;
}

function resolveApiUrl(path: string): string {
  if (path.startsWith("http://") || path.startsWith("https://")) return path;
  return `${API_URL}${path.startsWith("/") ? path : `/${path}`}`;
}

function parseLocationSource(raw: string): PhotoLocationSource {
  if (raw === "exif" || raw === "gpx_time" || raw === "manual") return raw;
  return "none";
}

function parseStatus(raw: string | undefined): PhotoProcessingStatus {
  if (raw === "pending" || raw === "processing" || raw === "failed") return raw;
  return "ready";
}

export function mapPhotoFromDto(dto: RoutePhotoDto): RoutePhoto {
  return {
    id: dto.id,
    route_id: dto.route_id,
    uploaded_by: dto.uploaded_by ?? null,
    uploader_display_name: dto.uploader_display_name ?? "",
    original_filename: dto.original_filename ?? "",
    status: parseStatus(dto.status),
    processing_error: dto.processing_error ?? null,
    width: dto.width,
    height: dto.height,
    size_bytes: dto.size_bytes,
    taken_at: dto.taken_at ?? null,
    lon: typeof dto.lon === "number" ? dto.lon : null,
    lat: typeof dto.lat === "number" ? dto.lat : null,
    location_source: parseLocationSource(dto.location_source),
    url: dto.url ? resolveApiUrl(dto.url) : null,
    thumb_url: dto.thumb_url ? resolveApiUrl(dto.thumb_url) : null,
    original_url: dto.original_url ? resolveApiUrl(dto.original_url) : null,
    original_size_bytes:
      typeof dto.original_size_bytes === "number"
        ? dto.original_size_bytes
        : null,
    original_mime: dto.original_mime ?? null,
    created_at: dto.created_at,
  };
}

export function mapPhotoFromEventPayload(raw: unknown): RoutePhoto | null {
  if (!raw || typeof raw !== "object") return null;
  const dto = raw as Partial<RoutePhotoDto>;
  if (typeof dto.id !== "string" || typeof dto.route_id !== "string") {
    return null;
  }
  return mapPhotoFromDto(dto as RoutePhotoDto);
}

export async function listPhotoCounts(): Promise<RoutePhotoCount[]> {
  return apiJson<RoutePhotoCountDto[]>("/routes/photo-counts");
}

export async function listRoutePhotos(routeId: string): Promise<RoutePhoto[]> {
  const dtos = await apiJson<RoutePhotoDto[]>(`/routes/${routeId}/photos`);
  return dtos.map(mapPhotoFromDto);
}

export async function uploadRoutePhoto(
  routeId: string,
  file: File,
  opts: { lon?: number; lat?: number } = {},
): Promise<RoutePhoto> {
  const form = new FormData();
  form.append("file", file, file.name);
  form.append("tz_offset_minutes", String(-new Date().getTimezoneOffset()));
  if (typeof opts.lon === "number" && typeof opts.lat === "number") {
    form.append("lon", String(opts.lon));
    form.append("lat", String(opts.lat));
  }

  const res = await assertApiOk(
    await apiFetch(`/routes/${routeId}/photos`, {
      method: "POST",
      body: form,
    }),
  );
  const dto = (await res.json()) as RoutePhotoDto;
  return mapPhotoFromDto(dto);
}

export async function updateRoutePhoto(
  routeId: string,
  photoId: string,
  patch: {
    lon?: number;
    lat?: number;
    clear_location?: boolean;
  },
): Promise<RoutePhoto> {
  const dto = await apiJson<RoutePhotoDto>(
    `/routes/${routeId}/photos/${photoId}`,
    {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(patch),
    },
  );
  return mapPhotoFromDto(dto);
}

export async function deleteRoutePhoto(
  routeId: string,
  photoId: string,
): Promise<void> {
  await assertApiOk(
    await apiFetch(`/routes/${routeId}/photos/${photoId}`, {
      method: "DELETE",
    }),
  );
}

export async function matchRoutePhotosToGpx(
  routeId: string,
  opts: { time_offset_secs?: number; overwrite_gpx_matches?: boolean } = {},
): Promise<MatchPhotosResult> {
  const dto = await apiJson<MatchPhotosDto>(
    `/routes/${routeId}/photos/match-gpx`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(opts),
    },
  );
  return {
    matched_count: dto.matched_count,
    photos: dto.photos.map(mapPhotoFromDto),
  };
}
