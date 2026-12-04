import type { PlaceResult } from "../api/placesApi";
import { mapState } from "./map.svelte";

export const PLACE_KIND_LABELS: Record<string, string> = {
  peak: "Szczyt",
  saddle: "Przełęcz",
  hut: "Schronisko",
  ridge: "Pasmo / Grań",
  valley: "Dolina",
  lake: "Staw / Jezioro",
  locality: "Polana / Miejsce",
  town: "Miejscowość",
  village: "Wieś",
  parking: "Parking",
};

export function zoomForPlaceKind(kind: string): number {
  switch (kind) {
    case "hut":
    case "parking":
      return 16;
    case "peak":
    case "saddle":
    case "locality":
      return 15.5;
    case "lake":
      return 14.5;
    case "valley":
      return 13.5;
    case "ridge":
    case "village":
      return 13;
    default:
      return 12;
  }
}

export class PlaceSearchController {
  query = $state("");
  open = $state(false);
  loading = $state(false);
  indexed = $state(true);
  results = $state<PlaceResult[]>([]);
  activeIdx = $state(0);

  private timer: ReturnType<typeof setTimeout> | null = null;
  private abort: AbortController | null = null;

  trimmedQuery = $derived(this.query.trim());
  showingRecent = $derived(this.trimmedQuery.length < 2);
  visibleItems = $derived(
    this.showingRecent ? mapState.recentSearches : this.results,
  );
  showDropdown = $derived(
    this.open && (this.showingRecent ? mapState.recentSearches.length > 0 : true),
  );

  syncQuery(nextQuery: string) {
    this.query = nextQuery;
    this.scheduleSearch();
  }

  scheduleSearch() {
    this.cancelPending();
    const q = this.query.trim();
    if (q.length < 2) {
      this.results = [];
      this.loading = false;
      this.indexed = true;
      return;
    }

    const controller = new AbortController();
    this.abort = controller;
    this.loading = true;

    this.timer = setTimeout(async () => {
      this.timer = null;
      try {
        const res = await mapState.searchPlacesQuery(q, 8, controller.signal);
        if (controller.signal.aborted) return;
        this.results = res.items;
        this.indexed = res.indexed;
        this.activeIdx = 0;
      } catch {
        if (!controller.signal.aborted) {
          this.results = [];
        }
      } finally {
        if (!controller.signal.aborted) {
          this.loading = false;
        }
      }
    }, 180);
  }

  cancelPending() {
    if (this.timer !== null) {
      clearTimeout(this.timer);
      this.timer = null;
    }
    this.abort?.abort();
    this.abort = null;
  }

  clampActiveIdx() {
    if (this.activeIdx >= this.visibleItems.length) {
      this.activeIdx = 0;
    }
  }

  selectPlace(place: PlaceResult) {
    mapState.recordRecentSearch(place);
    mapState.selectedPlace = place;
    mapState.flyTo(place.lon, place.lat, zoomForPlaceKind(place.kind));
    this.query = place.name;
    this.open = false;
  }

  removeRecent(placeId: string) {
    mapState.removeRecentSearch(placeId);
    if (this.activeIdx >= mapState.recentSearches.length) {
      this.activeIdx = Math.max(0, mapState.recentSearches.length - 1);
    }
    if (mapState.recentSearches.length === 0) {
      this.open = false;
    }
  }

  clearAllRecent() {
    mapState.clearRecentSearches();
    this.open = false;
  }

  clearSearch() {
    this.cancelPending();
    this.query = "";
    this.results = [];
    this.loading = false;
    this.activeIdx = 0;
    mapState.selectedPlace = null;
    this.open = mapState.recentSearches.length > 0;
  }

  moveSelection(delta: number) {
    const len = this.visibleItems.length;
    if (len === 0) return;
    this.activeIdx = (this.activeIdx + delta + len) % len;
  }
}
