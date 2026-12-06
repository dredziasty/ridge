import { subscribeRealtime } from "@/shared/api/realtimeClient";
import {
  deleteRoutePhoto,
  listPhotoCounts,
  listRoutePhotos,
  matchRoutePhotosToGpx,
  updateRoutePhoto,
} from "../api/photosApi";
import {
  formatPolishPlural,
  sortPhotos,
  upsertPhotoInList,
  type RoutePhoto,
} from "../model/photoTypes";
import { handlePhotoRealtimeFrame } from "./photoRealtime";
import { PhotoUploadQueueState } from "./photoUploadQueue.svelte";

class PhotoState {
  activeRouteId = $state<string | null>(null);
  photos = $state<RoutePhoto[]>([]);
  isLoading = $state(false);
  isMatchingGpx = $state(false);
  error = $state<string | null>(null);
  matchFeedback = $state<string | null>(null);

  selectedPhotoId = $state<string | null>(null);
  hoveredPhotoId = $state<string | null>(null);
  pinningPhotoId = $state<string | null>(null);

  countsByRouteId = $state<Record<string, number>>({});
  readonly uploads = new PhotoUploadQueueState((routeId, uploaded) => {
    this.upsertPhoto(routeId, uploaded);
  });

  private loadGeneration = 0;

  constructor() {
    subscribeRealtime((frame) => handlePhotoRealtimeFrame(this, frame));
  }

  get uploadQueue() {
    return this.uploads.items;
  }

  get activeUploadCount() {
    return this.uploads.activeCount;
  }

  selectedPhoto = $derived(
    this.selectedPhotoId
      ? (this.photos.find((p) => p.id === this.selectedPhotoId) ?? null)
      : null,
  );

  pinningPhoto = $derived(
    this.pinningPhotoId
      ? (this.photos.find((p) => p.id === this.pinningPhotoId) ?? null)
      : null,
  );

  pinnedPhotos = $derived(
    this.photos.filter((p) => p.lon !== null && p.lat !== null),
  );

  unpinnedPhotos = $derived(
    this.photos.filter((p) => p.lon === null || p.lat === null),
  );

  unpinnedWithTimestampCount = $derived(
    this.unpinnedPhotos.filter((p) => p.taken_at !== null).length,
  );

  processingCount = $derived(
    this.photos.filter(
      (p) => p.status === "pending" || p.status === "processing",
    ).length,
  );

  applyRemoteUpsert(photo: RoutePhoto, isCreate: boolean) {
    const routeId = photo.route_id;
    if (this.activeRouteId === routeId) {
      this.photos = upsertPhotoInList(this.photos, photo);
      this.setRouteCount(routeId, this.photos.length);
    } else if (isCreate) {
      this.setRouteCount(routeId, (this.countsByRouteId[routeId] ?? 0) + 1);
    }
  }

  applyRemoteFailed(routeId: string, photoId: string, errMsg: string) {
    if (this.activeRouteId !== routeId) return;
    this.photos = this.photos.map((p) =>
      p.id === photoId
        ? { ...p, status: "failed", processing_error: errMsg }
        : p,
    );
  }

  applyRemoteDelete(routeId: string, photoId: string) {
    if (this.activeRouteId === routeId) {
      this.removePhotoFromActiveList(routeId, photoId);
    } else if ((this.countsByRouteId[routeId] ?? 0) > 0) {
      this.setRouteCount(routeId, (this.countsByRouteId[routeId] ?? 1) - 1);
    }
  }

  applyRouteRemoved(routeId: string) {
    this.setRouteCount(routeId, 0);
    if (this.activeRouteId === routeId) {
      this.clearActiveRoute();
    }
  }

  private removePhotoFromActiveList(routeId: string, photoId: string) {
    const readyBefore = this.photos.filter((p) => p.status === "ready");
    const idx = readyBefore.findIndex((p) => p.id === photoId);
    const remaining = this.photos.filter((p) => p.id !== photoId);
    this.photos = remaining;
    this.setRouteCount(routeId, remaining.length);
    if (this.selectedPhotoId === photoId) {
      const readyAfter = remaining.filter((p) => p.status === "ready");
      this.selectedPhotoId =
        readyAfter.length > 0
          ? readyAfter[Math.min(Math.max(0, idx), readyAfter.length - 1)].id
          : null;
    }
    if (this.pinningPhotoId === photoId) {
      this.pinningPhotoId = null;
    }
  }

  private upsertPhoto(routeId: string, photo: RoutePhoto) {
    if (this.activeRouteId === routeId) {
      this.photos = upsertPhotoInList(this.photos, photo);
      this.setRouteCount(routeId, this.photos.length);
    } else if (photo.status === "pending") {
      this.setRouteCount(routeId, (this.countsByRouteId[routeId] ?? 0) + 1);
    }
  }

  clearError() { this.error = null; }
  clearMatchFeedback() { this.matchFeedback = null; }
  retryUpload(localId: string) { this.uploads.retry(localId); }
  dismissUploadItem(localId: string) { this.uploads.dismiss(localId); }
  clearFinishedUploads() { this.uploads.clearFinished(); }
  closeLightbox() { this.selectedPhotoId = null; }
  cancelPinning() { this.pinningPhotoId = null; }

  async refreshCounts() {
    try {
      const counts = await listPhotoCounts();
      const next: Record<string, number> = {};
      for (const entry of counts) {
        if (entry.count > 0) next[entry.route_id] = entry.count;
      }
      this.countsByRouteId = next;
    } catch (err) {
      console.error("Błąd pobierania liczby zdjęć:", err);
    }
  }

  private setRouteCount(routeId: string, count: number) {
    const next = { ...this.countsByRouteId };
    if (count > 0) next[routeId] = count;
    else delete next[routeId];
    this.countsByRouteId = next;
  }

  async loadForRoute(routeId: string | null, force = false) {
    if (!routeId) {
      this.clearActiveRoute();
      return;
    }
    if (!force && this.activeRouteId === routeId) return;

    const gen = ++this.loadGeneration;
    const isSameRouteRefresh = this.activeRouteId === routeId;
    this.activeRouteId = routeId;
    if (!isSameRouteRefresh) {
      this.isLoading = true;
      this.error = null;
      this.matchFeedback = null;
      this.selectedPhotoId = null;
      this.hoveredPhotoId = null;
      this.pinningPhotoId = null;
    }

    try {
      const items = await listRoutePhotos(routeId);
      if (this.loadGeneration !== gen || this.activeRouteId !== routeId) return;
      this.photos = sortPhotos(items);
      this.setRouteCount(routeId, items.length);
    } catch (err) {
      if (this.loadGeneration !== gen) return;
      console.error("Błąd wczytywania zdjęć trasy:", err);
      this.error =
        err instanceof Error ? err.message : "Nie udało się wczytać zdjęć";
      if (!isSameRouteRefresh) this.photos = [];
    } finally {
      if (this.loadGeneration === gen) {
        this.isLoading = false;
      }
    }
  }

  clearActiveRoute() {
    this.loadGeneration += 1;
    this.activeRouteId = null;
    this.photos = [];
    this.isLoading = false;
    this.error = null;
    this.matchFeedback = null;
    this.selectedPhotoId = null;
    this.hoveredPhotoId = null;
    this.pinningPhotoId = null;
  }

  enqueueUploads(routeId: string, files: FileList | File[]) {
    this.error = null;
    this.uploads.enqueue(routeId, files);
  }

  openLightbox(photoId: string) {
    const target = this.photos.find((p) => p.id === photoId);
    if (!target || target.status !== "ready") return;
    this.pinningPhotoId = null;
    this.selectedPhotoId = photoId;
  }

  stepLightbox(delta: 1 | -1) {
    const readyPhotos = this.photos.filter((p) => p.status === "ready");
    if (!this.selectedPhotoId || readyPhotos.length < 2) return;
    const idx = readyPhotos.findIndex((p) => p.id === this.selectedPhotoId);
    if (idx === -1) return;
    const nextIdx = (idx + delta + readyPhotos.length) % readyPhotos.length;
    this.selectedPhotoId = readyPhotos[nextIdx].id;
  }

  startPinning(photoId: string) {
    this.selectedPhotoId = null;
    this.pinningPhotoId = photoId;
  }

  async commitPin(lon: number, lat: number): Promise<boolean> {
    const routeId = this.activeRouteId;
    const photoId = this.pinningPhotoId;
    if (!routeId || !photoId) return false;
    this.pinningPhotoId = null;
    return this.updatePhoto(photoId, { lon, lat });
  }

  async updatePhoto(
    photoId: string,
    patch: {
      lon?: number;
      lat?: number;
      clear_location?: boolean;
    },
  ): Promise<boolean> {
    const routeId = this.activeRouteId;
    if (!routeId) return false;
    this.error = null;
    try {
      const updated = await updateRoutePhoto(routeId, photoId, patch);
      this.photos = sortPhotos(
        this.photos.map((p) => (p.id === photoId ? updated : p)),
      );
      return true;
    } catch (err) {
      console.error("Błąd aktualizacji zdjęcia:", err);
      this.error =
        err instanceof Error
          ? err.message
          : "Nie udało się zapisać zmian zdjęcia";
      return false;
    }
  }

  async deletePhoto(photoId: string): Promise<boolean> {
    const routeId = this.activeRouteId;
    if (!routeId) return false;
    this.error = null;
    try {
      await deleteRoutePhoto(routeId, photoId);
      this.removePhotoFromActiveList(routeId, photoId);
      return true;
    } catch (err) {
      console.error("Błąd usuwania zdjęcia:", err);
      this.error =
        err instanceof Error ? err.message : "Nie udało się usunąć zdjęcia";
      return false;
    }
  }

  async matchUnpinnedToGpx(
    timeOffsetSecs = 0,
    overwriteGpxMatches = false,
  ): Promise<number> {
    const routeId = this.activeRouteId;
    if (!routeId || this.isMatchingGpx) return 0;
    this.isMatchingGpx = true;
    this.error = null;
    this.matchFeedback = null;
    try {
      const result = await matchRoutePhotosToGpx(routeId, {
        time_offset_secs: timeOffsetSecs,
        overwrite_gpx_matches: overwriteGpxMatches,
      });
      this.photos = sortPhotos(result.photos);
      this.matchFeedback =
        result.matched_count > 0
          ? `Dopasowano ${formatPolishPlural(result.matched_count, "zdjęcie", "zdjęcia", "zdjęć")} do śladu GPX.`
          : "Nie znaleziono pasujących punktów czasowych na śladzie GPX.";
      return result.matched_count;
    } catch (err) {
      console.error("Błąd dopasowania zdjęć do GPX:", err);
      this.error =
        err instanceof Error
          ? err.message
          : "Nie udało się dopasować zdjęć do śladu GPX";
      return 0;
    } finally {
      this.isMatchingGpx = false;
    }
  }

  resetForLogout() {
    this.clearActiveRoute();
    this.countsByRouteId = {};
    this.uploads.reset();
  }
}

export const photoState = new PhotoState();
