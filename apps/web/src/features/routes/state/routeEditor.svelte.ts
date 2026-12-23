import {
  buildCumulativeDistancesM,
  trimRouteByDistance,
  type ElevationSample,
} from "@/shared/geo/elevation";
import { findWaypointInsertIndex } from "@/shared/geo/distance";
import { mapState } from "@/features/map/state/map.svelte";
import { DemoSessionCancelledError } from "@/features/demo/state/demoSessionGate";
import type { StudioConfig } from "@/features/studio/model/studioTypes";
import type { RouteAccessRole } from "../api/routesApi";
import {
  buildOutAndBackProfile,
  reverseElevationProfile,
} from "./routeGpx";
import type { RouteProfileState } from "./routeProfile.svelte";
import {
  fetchCombinedRoute,
  RouteSegmentCache,
} from "./routeSegmentFetcher";

interface EditBaseline {
  waypoints: [number, number][];
  routeCoords: [number, number][];
  distanceKm: number;
  elevationProfile: ElevationSample[] | null;
  ascentM: number | null;
  isGpxTrack: boolean;
  trackTimestamps: (number | null)[] | null;
}

export class RouteEditorState {
  waypoints = $state<[number, number][]>([]);
  routeCoords = $state<[number, number][]>([]);
  trackTimestamps = $state<(number | null)[] | null>(null);
  pendingTripDate = $state<string | null>(null);
  distanceKm = $state(0);
  isRouting = $state(false);
  isSaving = $state(false);
  isRefreshingElevation = $state(false);
  isGpxTrack = $state(false);

  activeRouteId = $state<string | null>(null);
  activeRouteAccessRole = $state<RouteAccessRole>("owner");
  activeRouteOwnerName = $state<string>("");
  activeStudioConfig = $state<StudioConfig | null>(null);
  pendingStudioConfigOverride = $state<StudioConfig | null>(null);

  editingRouteId = $state<string | null>(null);
  isEditDirty = $state(false);

  private routingRequest: AbortController | null = null;
  private segmentCache = new RouteSegmentCache();
  private editBaseline: EditBaseline | null = null;
  private profile: RouteProfileState;
  private onError?: (msg: string) => void;

  constructor(profile: RouteProfileState, onError?: (msg: string) => void) {
    this.profile = profile;
    this.onError = onError;
  }

  cumulativeDistancesM = $derived(buildCumulativeDistancesM(this.routeCoords));
  canEditActiveRoute = $derived(
    this.activeRouteId === null || this.activeRouteAccessRole !== "viewer",
  );
  isEditingSaved = $derived(this.editingRouteId !== null);
  canEditWaypoints = $derived(
    this.activeRouteId === null || this.editingRouteId !== null,
  );

  cancelRouting() {
    this.routingRequest?.abort();
    this.routingRequest = null;
    this.isRouting = false;
  }

  markMutated() {
    this.profile.trimRangeM = null;
    if (this.editingRouteId !== null) {
      this.isEditDirty = true;
    } else {
      this.activeRouteId = null;
    }
  }

  clearEditSession() {
    this.editingRouteId = null;
    this.editBaseline = null;
    this.isEditDirty = false;
    this.profile.trimRangeM = null;
  }

  captureEditBaseline() {
    this.editBaseline = {
      waypoints: this.waypoints.map((wp) => [wp[0], wp[1]] as [number, number]),
      routeCoords: this.routeCoords.map((c) => [c[0], c[1]] as [number, number]),
      distanceKm: this.distanceKm,
      elevationProfile: this.profile.elevationProfile
        ? this.profile.elevationProfile.map((s) => ({ ...s }))
        : null,
      ascentM: this.profile.ascentM,
      isGpxTrack: this.isGpxTrack,
      trackTimestamps: this.trackTimestamps ? [...this.trackTimestamps] : null,
    };
    this.isEditDirty = false;
  }

  beginEditingSavedRoute() {
    if (
      !this.activeRouteId ||
      !this.canEditActiveRoute ||
      this.editingRouteId === this.activeRouteId
    ) {
      return;
    }
    this.captureEditBaseline();
    this.editingRouteId = this.activeRouteId;
  }

  cancelEditingSavedRoute() {
    if (!this.editingRouteId) return;
    this.cancelRouting();
    this.profile.trimRangeM = null;
    if (this.editBaseline) {
      this.waypoints = this.editBaseline.waypoints;
      this.routeCoords = this.editBaseline.routeCoords;
      this.distanceKm = this.editBaseline.distanceKm;
      this.isGpxTrack = this.editBaseline.isGpxTrack;
      this.trackTimestamps = this.editBaseline.trackTimestamps;
      this.profile.setElevationFromProfile(
        this.editBaseline.elevationProfile,
        this.editBaseline.ascentM,
      );
    }
    this.clearEditSession();
    mapState.isDrawing = false;
  }

  startTrim(totalReferenceDistanceM: number) {
    if (this.routeCoords.length < 2 || totalReferenceDistanceM < 40) return;
    if (this.activeRouteId && !this.editingRouteId) {
      this.beginEditingSavedRoute();
    }
    this.profile.trimRangeM = [0, totalReferenceDistanceM];
  }

  applyTrim(): boolean {
    if (!this.profile.trimRangeM) return false;
    const [startM, endM] = this.profile.trimRangeM;
    const result = trimRouteByDistance(
      this.routeCoords,
      this.cumulativeDistancesM,
      this.waypoints,
      this.profile.elevationProfile,
      startM,
      endM,
      this.isGpxTrack,
      this.trackTimestamps,
    );
    if (!result) return false;

    this.cancelRouting();
    this.routeCoords = result.coords;
    this.trackTimestamps = result.trackTimestamps;
    this.waypoints = result.waypoints;
    this.distanceKm = result.distanceKm;
    this.profile.setElevationFromProfile(result.elevationProfile);
    this.markMutated();
    mapState.triggerFitRoute();
    return true;
  }

  async addPoint(coord: [number, number]) {
    this.isGpxTrack = false;
    this.trackTimestamps = null;
    this.waypoints = [...this.waypoints, coord];
    this.markMutated();
    await this.recalculate();
  }

  async moveWaypoint(index: number, coord: [number, number]) {
    if (index < 0 || index >= this.waypoints.length || !this.canEditWaypoints) {
      return;
    }
    this.isGpxTrack = false;
    this.trackTimestamps = null;
    this.waypoints = this.waypoints.map((wp, i) => (i === index ? coord : wp));
    this.markMutated();
    await this.recalculate();
  }

  async insertWaypoint(index: number, coord: [number, number]) {
    if (!this.canEditWaypoints) return;
    const clamped = Math.max(0, Math.min(this.waypoints.length, index));
    this.isGpxTrack = false;
    this.trackTimestamps = null;
    this.waypoints = [
      ...this.waypoints.slice(0, clamped),
      coord,
      ...this.waypoints.slice(clamped),
    ];
    this.markMutated();
    await this.recalculate();
  }

  async insertWaypointOnRoute(coord: [number, number]) {
    if (this.waypoints.length < 2) {
      await this.addPoint(coord);
      return;
    }
    const insertIdx = findWaypointInsertIndex(
      this.routeCoords,
      this.waypoints,
      coord,
    );
    await this.insertWaypoint(insertIdx, coord);
  }

  async removeWaypoint(index: number) {
    if (index < 0 || index >= this.waypoints.length || !this.canEditWaypoints) {
      return;
    }
    this.isGpxTrack = false;
    this.trackTimestamps = null;
    this.waypoints = this.waypoints.filter((_, i) => i !== index);
    this.markMutated();
    await this.recalculate();
  }

  async reverseRoute() {
    if (this.routeCoords.length < 2 && this.waypoints.length < 2) return;
    this.trackTimestamps = null;
    this.markMutated();

    if (this.isGpxTrack || this.waypoints.length < 2) {
      this.routeCoords = [...this.routeCoords].reverse();
      this.waypoints = [...this.waypoints].reverse();
      this.profile.setElevationFromProfile(
        reverseElevationProfile(this.profile.elevationProfile),
      );
      return;
    }
    this.waypoints = [...this.waypoints].reverse();
    await this.recalculate();
  }

  async makeOutAndBack() {
    if (this.routeCoords.length < 2 && this.waypoints.length < 2) return;
    this.trackTimestamps = null;
    this.markMutated();

    if (this.isGpxTrack) {
      const backCoords = this.routeCoords.slice(0, -1).reverse();
      this.routeCoords = [...this.routeCoords, ...backCoords];
      this.distanceKm *= 2;
      if (this.waypoints.length >= 2) {
        this.waypoints = [
          ...this.waypoints,
          ...this.waypoints.slice(0, -1).reverse(),
        ];
      }
      this.profile.setElevationFromProfile(
        buildOutAndBackProfile(this.profile.elevationProfile),
      );
      return;
    }
    const returnWaypoints = this.waypoints.slice(0, -1).reverse();
    this.waypoints = [...this.waypoints, ...returnWaypoints];
    await this.recalculate();
  }

  async undoPoint() {
    if (this.waypoints.length === 0 || !this.canEditWaypoints) return;
    this.isGpxTrack = false;
    this.waypoints = this.waypoints.slice(0, -1);
    this.markMutated();
    await this.recalculate();
  }

  clearRoute() {
    this.cancelRouting();
    this.isGpxTrack = false;
    this.waypoints = [];
    this.routeCoords = [];
    this.trackTimestamps = null;
    this.pendingTripDate = null;
    this.distanceKm = 0;
    this.activeRouteId = null;
    this.activeRouteAccessRole = "owner";
    this.activeRouteOwnerName = "";
    this.activeStudioConfig = null;
    this.clearEditSession();
    this.profile.reset();
  }

  private async recalculate() {
    this.cancelRouting();
    const waypoints = this.waypoints;

    if (waypoints.length < 2) {
      this.routeCoords = [];
      this.distanceKm = 0;
      this.profile.setElevationFromProfile(null);
      return;
    }

    const request = new AbortController();
    this.routingRequest = request;
    this.isRouting = true;

    try {
      const combined = await fetchCombinedRoute(
        waypoints,
        this.segmentCache,
        request.signal,
      );
      if (!combined) return;
      this.routeCoords = combined.coords;
      this.distanceKm = combined.distanceKm;
      this.profile.setElevationFromProfile(combined.profile);
    } catch (error) {
      if (!request.signal.aborted) {
        this.routeCoords = [];
        this.distanceKm = 0;
        this.profile.setElevationFromProfile(null);
        if (!(error instanceof DemoSessionCancelledError)) {
          console.error("Błąd wyznaczania trasy:", error);
          this.onError?.(
            error instanceof Error
              ? error.message
              : "Nie udało się wyznaczyć trasy",
          );
        }
      }
    } finally {
      if (this.routingRequest === request) {
        this.routingRequest = null;
        this.isRouting = false;
      }
    }
  }
}
