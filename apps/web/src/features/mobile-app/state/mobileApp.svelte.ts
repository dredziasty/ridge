import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import {
  buildArtifactDownloadUrl,
  fetchLatestMobileRelease,
  fetchMobileReleases,
} from "../api/mobileReleasesApi";
import type { MobileRelease } from "../model/mobileReleaseTypes";

class MobileAppState {
  latest = $state<MobileRelease | null>(null);
  history = $state<MobileRelease[]>([]);
  loading = $state(false);
  error = $state<string | null>(null);

  private generation = 0;

  reset() {
    this.generation += 1;
    this.latest = null;
    this.history = [];
    this.loading = false;
    this.error = null;
  }

  getDownloadUrl(releaseId: string, artifactId: string): string {
    return buildArtifactDownloadUrl(releaseId, artifactId);
  }

  async load(silent = false) {
    const gen = ++this.generation;
    if (!silent || (!this.latest && this.history.length === 0)) {
      this.loading = true;
      this.error = null;
    }

    try {
      const [latest, history] = await Promise.all([
        fetchLatestMobileRelease(),
        fetchMobileReleases(15),
      ]);
      if (this.generation !== gen) return;
      this.latest = latest;
      this.history = history;
      this.error = null;
    } catch (err) {
      if (this.generation !== gen) return;
      this.error =
        err instanceof Error
          ? err.message
          : "Nie udało się pobrać informacji o aplikacji mobilnej.";
    } finally {
      if (this.generation === gen) {
        this.loading = false;
      }
    }
  }

  subscribeLive(): () => void {
    return subscribeRealtime((frame: RealtimeFrame) => {
      if (
        frame.type === "mobile_releases_changed" ||
        frame.type === "reconnected" ||
        frame.type === "resync"
      ) {
        void this.load(true);
      }
    });
  }
}

export const mobileAppState = new MobileAppState();
