import type * as maplibregl from "maplibre-gl";
import { MAP_SEMANTIC_COLORS } from "@/shared/geo/routeColors";
import type { RoutePhoto } from "@/features/photos/model/photoTypes";

export const PHOTO_PIN_FALLBACK_ICON = "photo-pin-fallback";

const PIN_LOGICAL_SIZE = 36;
const PIN_PIXEL_RATIO = 2;
const PIN_CANVAS_SIZE = PIN_LOGICAL_SIZE * PIN_PIXEL_RATIO;
const PIN_SHADOW_PAD = 4 * PIN_PIXEL_RATIO;
const PIN_BORDER_WIDTH = 2.5 * PIN_PIXEL_RATIO;

export interface CoverCropRect {
  sx: number;
  sy: number;
  sSize: number;
}

/**
 * Computes a centered square source crop so any aspect ratio fills the
 * circular pin edge-to-edge without letterboxing or cropped strips.
 */
export function computeCoverCropRect(
  srcWidth: number,
  srcHeight: number,
): CoverCropRect {
  if (srcWidth <= 0 || srcHeight <= 0) {
    return { sx: 0, sy: 0, sSize: 0 };
  }
  const sSize = Math.min(srcWidth, srcHeight);
  return {
    sx: (srcWidth - sSize) / 2,
    sy: (srcHeight - sSize) / 2,
    sSize,
  };
}

export function photoPinIconId(photoId: string): string {
  return `photo-pin-${photoId}`;
}

function createPinCanvas(): {
  canvas: HTMLCanvasElement;
  ctx: CanvasRenderingContext2D;
  totalSize: number;
  center: number;
  radius: number;
} | null {
  const totalSize = PIN_CANVAS_SIZE + PIN_SHADOW_PAD * 2;
  const canvas = document.createElement("canvas");
  canvas.width = totalSize;
  canvas.height = totalSize;
  const ctx = canvas.getContext("2d");
  if (!ctx) return null;
  return {
    canvas,
    ctx,
    totalSize,
    center: totalSize / 2,
    radius: PIN_CANVAS_SIZE / 2,
  };
}

function drawPinFrameAndShadow(
  ctx: CanvasRenderingContext2D,
  center: number,
  radius: number,
): void {
  ctx.save();
  ctx.shadowColor = "rgba(0, 0, 0, 0.35)";
  ctx.shadowBlur = 5 * PIN_PIXEL_RATIO;
  ctx.shadowOffsetX = 0;
  ctx.shadowOffsetY = 2 * PIN_PIXEL_RATIO;
  ctx.beginPath();
  ctx.arc(center, center, radius - PIN_BORDER_WIDTH / 2, 0, Math.PI * 2);
  ctx.fillStyle = MAP_SEMANTIC_COLORS.surface;
  ctx.fill();
  ctx.restore();
}

function drawPinBorder(
  ctx: CanvasRenderingContext2D,
  center: number,
  radius: number,
): void {
  ctx.save();
  ctx.beginPath();
  ctx.arc(center, center, radius - PIN_BORDER_WIDTH / 2, 0, Math.PI * 2);
  ctx.lineWidth = PIN_BORDER_WIDTH;
  ctx.strokeStyle = MAP_SEMANTIC_COLORS.white;
  ctx.stroke();
  ctx.restore();
}

export function renderFallbackPinImageData(): ImageData | null {
  const setup = createPinCanvas();
  if (!setup) return null;
  const { ctx, totalSize, center, radius } = setup;

  drawPinFrameAndShadow(ctx, center, radius);

  ctx.save();
  ctx.beginPath();
  ctx.arc(center, center, radius - PIN_BORDER_WIDTH / 2, 0, Math.PI * 2);
  ctx.fillStyle = MAP_SEMANTIC_COLORS.surface;
  ctx.fill();
  ctx.restore();

  // Simple camera glyph centered inside the fallback circle
  ctx.save();
  ctx.strokeStyle = MAP_SEMANTIC_COLORS.inkSecondary;
  ctx.lineWidth = 1.8 * PIN_PIXEL_RATIO;
  ctx.lineJoin = "round";
  const w = 13 * PIN_PIXEL_RATIO;
  const h = 9.5 * PIN_PIXEL_RATIO;
  const left = center - w / 2;
  const top = center - h / 2 + 1;
  ctx.strokeRect(left, top, w, h);
  ctx.beginPath();
  ctx.arc(center, center + 1, 2.6 * PIN_PIXEL_RATIO, 0, Math.PI * 2);
  ctx.stroke();
  ctx.restore();

  drawPinBorder(ctx, center, radius);
  return ctx.getImageData(0, 0, totalSize, totalSize);
}

export function renderCircularPhotoPinImageData(
  bitmap: ImageBitmap,
): ImageData | null {
  const setup = createPinCanvas();
  if (!setup) return null;
  const { ctx, totalSize, center, radius } = setup;
  const crop = computeCoverCropRect(bitmap.width, bitmap.height);
  if (crop.sSize <= 0) return null;

  drawPinFrameAndShadow(ctx, center, radius);

  const innerR = radius - PIN_BORDER_WIDTH * 0.45;
  ctx.save();
  ctx.beginPath();
  ctx.arc(center, center, innerR, 0, Math.PI * 2);
  ctx.clip();
  ctx.drawImage(
    bitmap,
    crop.sx,
    crop.sy,
    crop.sSize,
    crop.sSize,
    center - innerR,
    center - innerR,
    innerR * 2,
    innerR * 2,
  );
  ctx.restore();

  drawPinBorder(ctx, center, radius);
  return ctx.getImageData(0, 0, totalSize, totalSize);
}

export function ensurePhotoPinFallbackImage(map: maplibregl.Map): void {
  if (map.hasImage(PHOTO_PIN_FALLBACK_ICON)) return;
  const data = renderFallbackPinImageData();
  if (data) {
    map.addImage(PHOTO_PIN_FALLBACK_ICON, data, { pixelRatio: PIN_PIXEL_RATIO });
  }
}

export interface PhotoPinIconManager {
  sync(photos: RoutePhoto[]): void;
  dispose(): void;
}

export function createPhotoPinIconManager(
  map: maplibregl.Map,
  onIconsUpdated: () => void,
): PhotoPinIconManager {
  const loadedUrls = new Map<string, string>();
  const inFlight = new Map<string, AbortController>();
  let disposed = false;

  const removeImage = (photoId: string) => {
    const iconId = photoPinIconId(photoId);
    if (map.hasImage(iconId)) {
      map.removeImage(iconId);
    }
    loadedUrls.delete(photoId);
  };

  return {
    sync(photos: RoutePhoto[]) {
      if (disposed) return;
      ensurePhotoPinFallbackImage(map);

      const activeIds = new Set<string>();
      for (const p of photos) {
        if (p.lon === null || p.lat === null) continue;
        activeIds.add(p.id);
        if (p.status !== "ready" || !p.thumb_url) continue;

        const thumbUrl = p.thumb_url;
        if (loadedUrls.get(p.id) === thumbUrl && map.hasImage(photoPinIconId(p.id))) {
          continue;
        }
        if (inFlight.has(p.id)) continue;

        const controller = new AbortController();
        inFlight.set(p.id, controller);

        void (async () => {
          try {
            const resp = await fetch(thumbUrl, {
              credentials: "same-origin",
              signal: controller.signal,
            });
            if (!resp.ok || disposed || controller.signal.aborted) return;
            const blob = await resp.blob();
            const bitmap = await createImageBitmap(blob);
            try {
              if (disposed || controller.signal.aborted) return;
              const imgData = renderCircularPhotoPinImageData(bitmap);
              if (!imgData) return;
              const iconId = photoPinIconId(p.id);
              if (map.hasImage(iconId)) {
                map.removeImage(iconId);
              }
              map.addImage(iconId, imgData, { pixelRatio: PIN_PIXEL_RATIO });
              loadedUrls.set(p.id, thumbUrl);
              onIconsUpdated();
            } finally {
              bitmap.close();
            }
          } catch {
            // Keep fallback icon on network/decode abort or transient failure
          } finally {
            inFlight.delete(p.id);
          }
        })();
      }

      for (const [id, ctrl] of inFlight) {
        if (!activeIds.has(id)) {
          ctrl.abort();
          inFlight.delete(id);
        }
      }
      for (const id of [...loadedUrls.keys()]) {
        if (!activeIds.has(id)) {
          removeImage(id);
        }
      }
    },

    dispose() {
      disposed = true;
      for (const ctrl of inFlight.values()) {
        ctrl.abort();
      }
      inFlight.clear();
      for (const id of [...loadedUrls.keys()]) {
        removeImage(id);
      }
      if (map.hasImage(PHOTO_PIN_FALLBACK_ICON)) {
        map.removeImage(PHOTO_PIN_FALLBACK_ICON);
      }
    },
  };
}
