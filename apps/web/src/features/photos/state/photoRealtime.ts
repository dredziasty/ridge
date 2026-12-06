import type { RealtimeFrame } from "@/shared/api/realtimeClient";
import { mapPhotoFromEventPayload } from "../api/photosApi";
import type { RoutePhoto } from "../model/photoTypes";

export interface PhotoRealtimeHost {
  readonly activeRouteId: string | null;
  applyRemoteUpsert(photo: RoutePhoto, isCreate: boolean): void;
  applyRemoteFailed(routeId: string, photoId: string, errMsg: string): void;
  applyRemoteDelete(routeId: string, photoId: string): void;
  applyRouteRemoved(routeId: string): void;
  loadForRoute(routeId: string | null, force?: boolean): Promise<void>;
  refreshCounts(): Promise<void>;
}

export function handlePhotoRealtimeFrame(
  host: PhotoRealtimeHost,
  frame: RealtimeFrame,
): void {
  if (
    frame.type === "photo_created" ||
    frame.type === "photo_ready" ||
    frame.type === "photo_updated"
  ) {
    const photo = mapPhotoFromEventPayload(frame.photo);
    if (photo) {
      host.applyRemoteUpsert(photo, frame.type === "photo_created");
    }
    return;
  }

  if (frame.type === "photo_failed") {
    const routeId = typeof frame.route_id === "string" ? frame.route_id : null;
    const photoId = typeof frame.photo_id === "string" ? frame.photo_id : null;
    const errMsg =
      typeof frame.error === "string"
        ? frame.error
        : "Błąd przetwarzania zdjęcia";
    if (routeId && photoId) {
      host.applyRemoteFailed(routeId, photoId, errMsg);
    }
    return;
  }

  if (frame.type === "photo_deleted") {
    const routeId = typeof frame.route_id === "string" ? frame.route_id : null;
    const photoId = typeof frame.photo_id === "string" ? frame.photo_id : null;
    if (routeId && photoId) {
      host.applyRemoteDelete(routeId, photoId);
    }
    return;
  }

  if (frame.type === "photos_matched") {
    const routeId = typeof frame.route_id === "string" ? frame.route_id : null;
    if (routeId && host.activeRouteId === routeId) {
      void host.loadForRoute(routeId, true);
    }
    return;
  }

  if (frame.type === "route_changed") {
    if (frame.kind === "shares") {
      void host.refreshCounts();
    }
    return;
  }

  if (frame.type === "route_removed") {
    const routeId = typeof frame.route_id === "string" ? frame.route_id : null;
    if (routeId) {
      host.applyRouteRemoved(routeId);
    }
    return;
  }

  if (frame.type === "resync" || frame.type === "reconnected") {
    if (host.activeRouteId) {
      void host.loadForRoute(host.activeRouteId, true);
    }
    void host.refreshCounts();
  }
}
