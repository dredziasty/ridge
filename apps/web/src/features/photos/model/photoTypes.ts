export type PhotoLocationSource = "exif" | "gpx_time" | "manual" | "none";
export type PhotoProcessingStatus =
  | "pending"
  | "processing"
  | "ready"
  | "failed";

export interface RoutePhoto {
  id: string;
  route_id: string;
  uploaded_by: string | null;
  uploader_display_name: string;
  original_filename: string;
  status: PhotoProcessingStatus;
  processing_error: string | null;
  width: number;
  height: number;
  size_bytes: number;
  taken_at: string | null;
  lon: number | null;
  lat: number | null;
  location_source: PhotoLocationSource;
  url: string | null;
  thumb_url: string | null;
  original_url: string | null;
  original_size_bytes: number | null;
  original_mime: string | null;
  created_at: string;
}

export type UploadStatus = "queued" | "uploading" | "done" | "error";

export interface UploadQueueItem {
  localId: string;
  routeId: string;
  file: File;
  filename: string;
  status: UploadStatus;
  error: string | null;
}

export interface MatchPhotosResult {
  matched_count: number;
  photos: RoutePhoto[];
}

export interface RoutePhotoCount {
  route_id: string;
  count: number;
}

export function formatBytesCompact(bytes: number | null | undefined): string {
  if (!bytes || bytes <= 0) return "";
  if (bytes < 1024) return `${bytes} B`;
  const kb = bytes / 1024;
  if (kb < 1024) return `${Math.round(kb)} KB`;
  return `${(kb / 1024).toFixed(1)} MB`;
}

export function formatPhotoDateTime(iso: string | null): string {
  if (!iso) return "";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "";
  return d.toLocaleString("pl-PL", {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  });
}

export function formatTripDate(ymd: string | null | undefined): string {
  if (!ymd) return "";
  const parts = ymd.split("-");
  if (parts.length !== 3) return ymd;
  return `${parts[2]}.${parts[1]}.${parts[0]}`;
}

export function formatPolishPlural(
  n: number,
  one: string,
  few: string,
  many: string,
): string {
  const abs = Math.abs(n);
  const mod10 = abs % 10;
  const mod100 = abs % 100;
  if (abs === 1) return `${n} ${one}`;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return `${n} ${few}`;
  }
  return `${n} ${many}`;
}

export function locationSourceLabel(source: PhotoLocationSource): string {
  switch (source) {
    case "exif":
      return "GPS ze zdjęcia";
    case "gpx_time":
      return "Dopasowano z GPX";
    case "manual":
      return "Przypięte ręcznie";
    default:
      return "Brak lokalizacji";
  }
}

export function sortPhotos(list: RoutePhoto[]): RoutePhoto[] {
  return [...list].sort((a, b) => {
    const ta = a.taken_at ?? a.created_at;
    const tb = b.taken_at ?? b.created_at;
    return ta.localeCompare(tb) || a.created_at.localeCompare(b.created_at);
  });
}

export function upsertPhotoInList(
  list: RoutePhoto[],
  photo: RoutePhoto,
): RoutePhoto[] {
  const exists = list.some((p) => p.id === photo.id);
  const next = exists
    ? list.map((p) => (p.id === photo.id ? photo : p))
    : [...list, photo];
  return sortPhotos(next);
}
