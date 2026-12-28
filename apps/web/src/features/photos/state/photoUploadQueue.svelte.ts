import { uploadRoutePhoto } from "../api/photosApi";
import type { RoutePhoto, UploadQueueItem } from "../model/photoTypes";

const MAX_CONCURRENT_UPLOADS = 5;
const MAX_CLIENT_UPLOAD_BYTES = 25 * 1024 * 1024;
const ALLOWED_IMAGE_EXTS = /\.(jpe?g|png|webp)$/i;
const ALLOWED_IMAGE_MIMES = new Set(["image/jpeg", "image/png", "image/webp"]);

let nextLocalId = 1;

export class PhotoUploadQueueState {
  items = $state<UploadQueueItem[]>([]);
  private inFlight = 0;
  private onUploaded: (routeId: string, photo: RoutePhoto) => void;

  constructor(onUploaded: (routeId: string, photo: RoutePhoto) => void) {
    this.onUploaded = onUploaded;
  }

  activeCount = $derived(
    this.items.filter(
      (item) => item.status === "queued" || item.status === "uploading",
    ).length,
  );

  enqueue(routeId: string, files: FileList | File[]) {
    const list = Array.from(files);
    if (list.length === 0) return;

    const added: UploadQueueItem[] = [];
    for (const file of list) {
      const localId = `up-${nextLocalId++}`;
      const validType =
        ALLOWED_IMAGE_MIMES.has(file.type) || ALLOWED_IMAGE_EXTS.test(file.name);
      if (!validType) {
        added.push({
          localId,
          routeId,
          file,
          filename: file.name,
          status: "error",
          error: "Obsługiwane formaty: JPEG, PNG, WebP",
        });
        continue;
      }
      if (file.size > MAX_CLIENT_UPLOAD_BYTES) {
        added.push({
          localId,
          routeId,
          file,
          filename: file.name,
          status: "error",
          error: "Plik przekracza limit 25 MB",
        });
        continue;
      }
      added.push({
        localId,
        routeId,
        file,
        filename: file.name,
        status: "queued",
        error: null,
      });
    }

    this.items = [...this.items, ...added];
    this.pump();
  }

  retry(localId: string) {
    this.items = this.items.map((item) =>
      item.localId === localId && item.status === "error"
        ? { ...item, status: "queued", error: null }
        : item,
    );
    this.pump();
  }

  dismiss(localId: string) {
    this.items = this.items.filter((item) => item.localId !== localId);
  }

  clearFinished() {
    this.items = this.items.filter(
      (item) => item.status === "queued" || item.status === "uploading",
    );
  }

  reset() {
    this.items = [];
  }

  private pump() {
    while (this.inFlight < MAX_CONCURRENT_UPLOADS) {
      const next = this.items.find((item) => item.status === "queued");
      if (!next) break;
      this.inFlight += 1;
      this.items = this.items.map((item) =>
        item.localId === next.localId
          ? { ...item, status: "uploading", error: null }
          : item,
      );
      void this.runSingle(next);
    }
  }

  private async runSingle(item: UploadQueueItem) {
    try {
      const uploaded = await uploadRoutePhoto(item.routeId, item.file);
      this.items = this.items.map((q) =>
        q.localId === item.localId ? { ...q, status: "done", error: null } : q,
      );
      this.onUploaded(item.routeId, uploaded);
    } catch (err) {
      const message =
        err instanceof Error ? err.message : "Nie udało się wysłać zdjęcia";
      this.items = this.items.map((q) =>
        q.localId === item.localId
          ? { ...q, status: "error", error: message }
          : q,
      );
    } finally {
      this.inFlight = Math.max(0, this.inFlight - 1);
      this.pump();
    }
  }
}
