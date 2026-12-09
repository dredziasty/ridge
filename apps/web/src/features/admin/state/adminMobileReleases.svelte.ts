import {
  subscribeRealtime,
  type RealtimeFrame,
} from "@/shared/api/realtimeClient";
import type {
  MobileRelease,
  ReleaseStorageStats,
} from "@/features/mobile-app/model/mobileReleaseTypes";
import {
  attachMobileArtifact,
  deleteMobileArtifact,
  deleteMobileRelease,
  fetchAdminMobileReleases,
  updateMobileReleaseChangelog,
  uploadMobileRelease,
  type AttachMobileArtifactInput,
  type PublishMobileReleaseInput,
} from "../api/adminMobileReleasesApi";

class AdminMobileReleasesState {
  releases = $state<MobileRelease[]>([]);
  storage = $state<ReleaseStorageStats | null>(null);
  maxUploadMb = $state(95);
  loading = $state(false);
  error = $state<string | null>(null);
  uploading = $state(false);
  uploadProgress = $state(0);

  private generation = 0;

  latestVersionLabel = $derived(
    this.releases.length > 0 ? `v${this.releases[0].version_name}` : null,
  );

  reset() {
    this.generation += 1;
    this.releases = [];
    this.storage = null;
    this.maxUploadMb = 95;
    this.loading = false;
    this.error = null;
    this.uploading = false;
    this.uploadProgress = 0;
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
      this.maxUploadMb = payload.maxUploadMb;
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

  async publishRelease(input: PublishMobileReleaseInput) {
    this.uploading = true;
    this.uploadProgress = 0;
    try {
      await uploadMobileRelease(input, (fraction) => {
        this.uploadProgress = fraction;
      });
      await this.load(true);
    } finally {
      this.uploading = false;
      this.uploadProgress = 0;
    }
  }

  async attachArtifact(releaseId: string, input: AttachMobileArtifactInput) {
    this.uploading = true;
    this.uploadProgress = 0;
    try {
      await attachMobileArtifact(releaseId, input, (fraction) => {
        this.uploadProgress = fraction;
      });
      await this.load(true);
    } finally {
      this.uploading = false;
      this.uploadProgress = 0;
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
