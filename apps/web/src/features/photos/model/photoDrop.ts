const GPX_EXT_RE = /\.gpx$/i;
const IMAGE_EXT_RE = /\.(jpe?g|png|webp)$/i;
const IMAGE_MIMES = new Set(["image/jpeg", "image/png", "image/webp"]);

const handledDropEvents = new WeakSet<Event>();

export interface DropFileLike {
  readonly name: string;
  readonly type: string;
}

export function isGpxFile(file: DropFileLike): boolean {
  return GPX_EXT_RE.test(file.name);
}

export function isSupportedImageFile(file: DropFileLike): boolean {
  return IMAGE_EXT_RE.test(file.name) || IMAGE_MIMES.has(file.type);
}

/**
 * Marks a `drop` event as consumed by an inner dropzone (e.g. `RouteJournalTab`)
 * without calling `stopPropagation()`, so outer containers (`MapPage`) can still
 * reset drag-overlay state (`dragDepth = 0`) while skipping duplicate enqueueing.
 */
export function markDropEventHandled(event: Event): void {
  handledDropEvents.add(event);
}

export function isDropEventHandled(event: Event): boolean {
  return handledDropEvents.has(event);
}

export type MapDropAction<T extends DropFileLike> =
  | { kind: "none" }
  | { kind: "gpx"; file: T }
  | { kind: "photos"; files: T[] };

/**
 * Resolves a drop on the sidebar `RouteJournalTab` dropzone.
 * Returns the files to enqueue when consumed, or `null` when ignored (e.g. GPX files
 * that should bubble up to `MapPage` for track import).
 */
export function resolveJournalDrop<T extends DropFileLike>(
  event: Event,
  files: Iterable<T>,
  canAcceptPhotos: boolean,
): T[] | null {
  if (!canAcceptPhotos || isDropEventHandled(event)) return null;
  const list = Array.from(files);
  if (list.length === 0) return null;
  if (list.some(isGpxFile)) return null;
  markDropEventHandled(event);
  return list;
}

/**
 * Resolves a drop on the outer `MapPage` container.
 * Skips events already consumed by a nested dropzone.
 */
export function resolveMapDrop<T extends DropFileLike>(
  event: Event,
  files: Iterable<T>,
  canAcceptPhotos: boolean,
): MapDropAction<T> {
  if (isDropEventHandled(event)) return { kind: "none" };
  const list = Array.from(files);
  if (list.length === 0) return { kind: "none" };
  const gpxFile = list.find(isGpxFile);
  if (gpxFile) {
    markDropEventHandled(event);
    return { kind: "gpx", file: gpxFile };
  }
  if (!canAcceptPhotos) return { kind: "none" };
  const imageFiles = list.filter(isSupportedImageFile);
  if (imageFiles.length === 0) return { kind: "none" };
  markDropEventHandled(event);
  return { kind: "photos", files: imageFiles };
}
