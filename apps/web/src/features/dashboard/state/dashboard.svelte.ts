import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import { fetchRouteStats } from "../api/dashboardApi";
import type { RouteStats, StatsScope } from "../model/dashboardTypes";

const LIVE_REFRESH_DEBOUNCE_MS = 350;

class DashboardState {
  scope = $state<StatsScope>("all");
  year = $state<number | null>(null);
  stats = $state<RouteStats | null>(null);
  isLoading = $state(false);
  error = $state<string | null>(null);

  private requestGeneration = 0;

  reset() {
    this.requestGeneration += 1;
    this.scope = "all";
    this.year = null;
    this.stats = null;
    this.isLoading = false;
    this.error = null;
  }

  async load(silent = false): Promise<void> {
    const gen = ++this.requestGeneration;
    if (!silent || !this.stats) {
      this.isLoading = true;
      this.error = null;
    }

    try {
      const next = await fetchRouteStats(this.scope, this.year);
      if (this.requestGeneration !== gen) return;

      // If the active year no longer exists under the current scope, fall back to all years.
      if (this.year !== null && !next.available_years.includes(this.year)) {
        this.year = null;
        const fallback = await fetchRouteStats(this.scope, null);
        if (this.requestGeneration !== gen) return;
        this.stats = fallback;
      } else {
        this.stats = next;
      }
      this.error = null;
    } catch (err) {
      if (this.requestGeneration !== gen) return;
      console.error("Błąd pobierania statystyk wycieczek:", err);
      if (!silent || !this.stats) {
        this.error =
          err instanceof Error
            ? err.message
            : "Nie udało się pobrać statystyk wycieczek";
      }
    } finally {
      if (this.requestGeneration === gen) {
        this.isLoading = false;
      }
    }
  }

  setScope(next: StatsScope): void {
    if (this.scope === next) return;
    this.scope = next;
    void this.load();
  }

  setYear(next: number | null): void {
    if (this.year === next) return;
    this.year = next;
    void this.load();
  }

  subscribeLive(): () => void {
    let timer: ReturnType<typeof setTimeout> | null = null;

    const clearTimer = () => {
      if (timer !== null) {
        clearTimeout(timer);
        timer = null;
      }
    };

    const scheduleReload = () => {
      clearTimer();
      timer = setTimeout(() => {
        timer = null;
        void this.load(true);
      }, LIVE_REFRESH_DEBOUNCE_MS);
    };

    const unsubscribe = subscribeRealtime((frame: RealtimeFrame) => {
      if (frame.type === "route_changed" || frame.type === "route_removed") {
        scheduleReload();
        return;
      }
      if (frame.type === "reconnected" || frame.type === "resync") {
        clearTimer();
        void this.load(true);
      }
    });

    return () => {
      unsubscribe();
      clearTimer();
    };
  }
}

export const dashboardState = new DashboardState();
