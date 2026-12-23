import type {
  RouteGeometrySummary,
  SavedRoute,
} from "@/features/routes/model/routeTypes";
import type { RouteProfilePlace } from "@/features/map/api/placesApi";
import type {
  DemCropQuery,
  RouteDemData,
  RoutePlacesResponse,
  StudioConfig,
} from "@/features/studio/model/studioTypes";
import {
  fetchShowcaseDemBinary,
  fetchShowcaseManifest,
  fetchShowcasePlaces,
  fetchShowcaseRouteDetail,
} from "../api/showcaseApi";
import {
  loadShowcaseStudioConfigs,
  saveShowcaseStudioConfigs,
} from "../model/demoGuestStorage";
import {
  showcaseDetailToSavedRoute,
  showcaseSlugFromId,
  type ShowcaseManifest,
  type ShowcaseRouteDetail,
} from "../model/demoTypes";
import {
  projectShowcasePlaces,
  resampleShowcaseDem,
} from "../model/showcaseDemCrop";

/**
 * In-memory cache and static asset loader for curated showcase routes
 * (`manifest.json`, `route.json`, `dem.bin`, `places.json`) plus local
 * Studio config overrides stored in `localStorage`.
 */
export class DemoShowcaseCache {
  private manifestPromise: Promise<ShowcaseManifest | null> | null = null;
  private details = new Map<string, ShowcaseRouteDetail>();
  private dems = new Map<string, RouteDemData>();
  private places = new Map<string, RoutePlacesResponse>();
  private studioConfigs: Record<string, StudioConfig> =
    loadShowcaseStudioConfigs();

  async loadManifest(
    current: ShowcaseManifest | null,
    onLoaded: (manifest: ShowcaseManifest) => void,
  ): Promise<ShowcaseManifest | null> {
    if (current) return current;
    if (this.manifestPromise) return this.manifestPromise;

    this.manifestPromise = (async () => {
      try {
        const loaded = await fetchShowcaseManifest();
        onLoaded(loaded);
        return loaded;
      } catch (err) {
        console.error("Nie udało się wczytać manifestu tras pokazowych:", err);
        return null;
      } finally {
        this.manifestPromise = null;
      }
    })();
    return this.manifestPromise;
  }

  async loadDetail(slug: string): Promise<ShowcaseRouteDetail> {
    const cached = this.details.get(slug);
    if (cached) return cached;
    const detail = await fetchShowcaseRouteDetail(slug);
    this.details.set(slug, detail);
    return detail;
  }

  async loadSavedRoute(id: string): Promise<{
    route: SavedRoute;
    profilePlaces: RouteProfilePlace[];
  } | null> {
    const slug = showcaseSlugFromId(id);
    if (!slug) return null;
    const detail = await this.loadDetail(slug);
    return {
      route: showcaseDetailToSavedRoute(detail, this.studioConfigs[id]),
      profilePlaces: detail.profile_places ?? [],
    };
  }

  async listGeometries(slugs: string[]): Promise<RouteGeometrySummary[]> {
    const loaded = await Promise.all(
      slugs.map((slug) => this.loadDetail(slug).catch(() => null)),
    );
    const out: RouteGeometrySummary[] = [];
    for (const detail of loaded) {
      if (!detail) continue;
      out.push({
        id: detail.id,
        name: detail.name,
        distance_km: detail.distance_km,
        ascent_m: detail.ascent_m,
        tags: detail.tags,
        planned_for_print: false,
        print_count: 0,
        coords: detail.route_coords,
        access_role: "viewer",
      });
    }
    return out;
  }

  saveStudioConfig(routeId: string, config: StudioConfig): void {
    this.studioConfigs = { ...this.studioConfigs, [routeId]: config };
    saveShowcaseStudioConfigs(this.studioConfigs);
  }

  async loadTerrain(
    routeId: string,
    routeCoords: [number, number][],
    crop: DemCropQuery,
    maxGrid: number,
    signal?: AbortSignal,
  ): Promise<{ dem: RouteDemData; places: RoutePlacesResponse }> {
    const slug = showcaseSlugFromId(routeId);
    if (!slug) throw new Error("Nieprawidłowy identyfikator trasy pokazowej");

    const detail = await this.loadDetail(slug);
    let baseDem = this.dems.get(slug);
    let basePlaces = this.places.get(slug);

    if (!baseDem || !basePlaces) {
      const [fetchedDem, fetchedPlaces] = await Promise.all([
        baseDem ?? fetchShowcaseDemBinary(slug, detail.dem_source, signal),
        basePlaces ??
          fetchShowcasePlaces(slug, signal).catch(() => ({
            items: [],
            indexed: false,
          })),
      ]);
      baseDem = fetchedDem;
      basePlaces = fetchedPlaces;
      this.dems.set(slug, baseDem);
      this.places.set(slug, basePlaces);
    }

    const coords = routeCoords.length >= 2 ? routeCoords : detail.route_coords;
    return {
      dem: resampleShowcaseDem(baseDem, coords, detail.dem_crop, crop, maxGrid),
      places: projectShowcasePlaces(basePlaces, coords, crop, 15),
    };
  }
}
