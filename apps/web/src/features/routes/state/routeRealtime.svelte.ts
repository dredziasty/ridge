import { mapState } from "@/features/map/state/map.svelte";
import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import type { RouteCollectionState } from "./routeCollection.svelte";
import type { RouteEditorState } from "./routeEditor.svelte";
import {
  loadRouteIntoEditor,
  type RoutePersistenceDeps,
} from "./routePersistence";
import type { RouteProfileState } from "./routeProfile.svelte";

const LIST_REFRESH_DEBOUNCE_MS = 250;

export class RouteRealtimeState {
  syncNotice = $state<string | null>(null);
  remoteGeometryConflict = $state(false);

  private listRefreshTimer: ReturnType<typeof setTimeout> | null = null;
  private readonly editor: RouteEditorState;
  private readonly profile: RouteProfileState;
  private readonly collection: RouteCollectionState;
  private readonly setError: (msg: string) => void;

  constructor(deps: RoutePersistenceDeps) {
    this.editor = deps.editor;
    this.profile = deps.profile;
    this.collection = deps.collection;
    this.setError = deps.setError;
    subscribeRealtime((frame) => this.handleFrame(frame));
  }

  private get persistenceDeps(): RoutePersistenceDeps {
    return {
      editor: this.editor,
      profile: this.profile,
      collection: this.collection,
      setError: this.setError,
    };
  }

  dismissSyncNotice() {
    this.syncNotice = null;
  }

  dismissGeometryConflict() {
    this.remoteGeometryConflict = false;
  }

  async reloadConflictingRoute() {
    const id = this.editor.activeRouteId;
    this.remoteGeometryConflict = false;
    if (!id) return;
    await loadRouteIntoEditor(this.persistenceDeps, id, {
      fitBounds: false,
      preserveEditMode: false,
    });
  }

  reset() {
    if (this.listRefreshTimer !== null) {
      clearTimeout(this.listRefreshTimer);
      this.listRefreshTimer = null;
    }
    this.syncNotice = null;
    this.remoteGeometryConflict = false;
  }

  private scheduleListRefresh(immediate = false) {
    if (this.listRefreshTimer !== null) {
      clearTimeout(this.listRefreshTimer);
      this.listRefreshTimer = null;
    }
    if (immediate) {
      void this.refreshListAndSyncActiveRole();
      return;
    }
    this.listRefreshTimer = setTimeout(() => {
      this.listRefreshTimer = null;
      void this.refreshListAndSyncActiveRole();
    }, LIST_REFRESH_DEBOUNCE_MS);
  }

  private async refreshListAndSyncActiveRole() {
    await this.collection.refreshSavedRoutes(() => {
      // Silent background sync must not overwrite foreground action errors.
    });
    const activeId = this.editor.activeRouteId;
    if (!activeId) return;

    const latest = this.collection.savedRoutes.find((r) => r.id === activeId);
    if (!latest) {
      this.remoteGeometryConflict = false;
      this.editor.clearRoute();
      mapState.isDrawing = false;
      this.syncNotice = "Otwarta trasa nie jest już dostępna.";
      return;
    }

    const prevRole = this.editor.activeRouteAccessRole;
    this.editor.activeRouteAccessRole = latest.access_role;
    this.editor.activeRouteOwnerName =
      latest.owner_display_name || latest.owner_username || "";

    if (prevRole !== "viewer" && latest.access_role === "viewer") {
      if (this.editor.isEditingSaved) {
        this.editor.cancelEditingSavedRoute();
      }
      this.remoteGeometryConflict = false;
      this.syncNotice =
        "Twoje uprawnienia do otwartej trasy zostały zmienione na podgląd.";
    }
  }

  private handleFrame(frame: RealtimeFrame) {
    if (frame.type === "route_changed") {
      const routeId =
        typeof frame.route_id === "string" ? frame.route_id : null;
      const kind = typeof frame.kind === "string" ? frame.kind : "";
      if (!routeId) return;

      this.scheduleListRefresh(false);

      if (this.editor.activeRouteId !== routeId) return;

      if (kind === "geometry" || kind === "elevation") {
        if (this.editor.isEditingSaved && this.editor.isEditDirty) {
          this.remoteGeometryConflict = true;
        } else {
          void loadRouteIntoEditor(this.persistenceDeps, routeId, {
            fitBounds: false,
            preserveEditMode: this.editor.isEditingSaved,
            silent: true,
          });
        }
      }
      return;
    }

    if (frame.type === "route_removed") {
      const routeId =
        typeof frame.route_id === "string" ? frame.route_id : null;
      const reason = typeof frame.reason === "string" ? frame.reason : "";
      if (!routeId) return;

      this.collection.savedRoutes = this.collection.savedRoutes.filter(
        (r) => r.id !== routeId,
      );
      this.collection.allRouteGeometries =
        this.collection.allRouteGeometries.filter((g) => g.id !== routeId);

      if (this.editor.activeRouteId === routeId) {
        this.remoteGeometryConflict = false;
        this.editor.clearRoute();
        mapState.isDrawing = false;
        this.syncNotice =
          reason === "unshared"
            ? "Dostęp do otwartej trasy został cofnięty."
            : reason === "left"
              ? "Opuszczono trasę na innym urządzeniu."
              : "Otwarta trasa została usunięta.";
      }
      return;
    }

    if (frame.type === "resync" || frame.type === "reconnected") {
      if (
        this.collection.savedRoutes.length > 0 ||
        this.editor.activeRouteId !== null
      ) {
        this.scheduleListRefresh(true);
      }
      const activeId = this.editor.activeRouteId;
      if (activeId && !this.editor.isEditingSaved) {
        void loadRouteIntoEditor(this.persistenceDeps, activeId, {
          fitBounds: false,
          silent: true,
        });
      }
    }
  }
}
