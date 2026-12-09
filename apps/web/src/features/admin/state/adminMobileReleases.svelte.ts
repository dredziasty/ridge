import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import type {
  MobileRelease,
  ReleaseStorageStats,
} from "@/features/mobile-app/model/mobileReleaseTypes";
import {
  deleteMobileArtifact,
  deleteMobileRelease,
  fetchAdminMobileReleases,
  updateMobileReleaseChangelog,
} from "../api/adminMobileReleasesApi";

class AdminMobileReleasesState {
  releases = $state<MobileRelease[]>([]);
  storage = $state<ReleaseStorageStats | null>(null);
  loading = $state(false);
  error = $state<string | null>(null);

  private generation = 0;

  latestVersionLabel = $derived(
    this.releases.length > 0 ? `v${this.releases[0].version_name}` : null,
  );

  reset() {
    this.generation += 1;
    this.releases = [];
    this.storage = null;
    this.loading = false;
    this.error = null;
  }

  async load(silent = false) {
    const gen = ++this.generation;
    if (!silent || this.releases.length === 0) {
      this.loading = true;
      this.error = null;
    }
    try {
      const payload = await fetchAdminMobileReleases();
      if (this.generation !== gen) return;
      this.releases = payload.releases;
      this.storage = payload.storage;
      this.error = null;
    } catch (err) {
      if (this.generation !== gen) return;
      console.error("Błąd pobierania wydań mobilnych:", err);
      if (!silent || this.releases.length === 0) {
        this.error =
          err instanceof Error
            ? err.message
            : "Nie udało się pobrać wydań mobilnych";
      }
    } finally {
      if (this.generation === gen) {
        this.loading = false;
      }
    }
  }

  async saveChangelog(releaseId: string, changelog: string) {
    await updateMobileReleaseChangelog(releaseId, changelog);
    await this.load(true);
  }

  async removeRelease(releaseId: string) {
    await deleteMobileRelease(releaseId);
    await this.load(true);
  }

  async removeArtifact(releaseId: string, artifactId: string) {
    await deleteMobileArtifact(releaseId, artifactId);
    await this.load(true);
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

export const adminMobileReleasesState = new AdminMobileReleasesState();
