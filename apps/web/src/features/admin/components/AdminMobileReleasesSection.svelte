<script lang="ts">
  import { ExternalLink, Plus, RefreshCw, Smartphone } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Button, Modal } from "@/shared/ui";
  import {
    formatFileSize,
    type MobileRelease,
    type MobileReleaseArtifact,
  } from "@/features/mobile-app/model/mobileReleaseTypes";
  import { adminMobileReleasesState } from "../state/adminMobileReleases.svelte";
  import AdminMobileReleaseCard from "./AdminMobileReleaseCard.svelte";
  import MobileReleaseUploadModal from "./MobileReleaseUploadModal.svelte";

  let uploadOpen = $state(false);
  let attachTarget = $state<MobileRelease | null>(null);
  let deleteReleaseTarget = $state<MobileRelease | null>(null);
  let deleteArtifactTarget = $state<{
    release: MobileRelease;
    artifact: MobileReleaseArtifact;
  } | null>(null);
  let deleteBusy = $state(false);
  let actionError = $state<string | null>(null);

  function openNewReleaseModal() {
    attachTarget = null;
    uploadOpen = true;
  }

  function openAttachModal(release: MobileRelease) {
    attachTarget = release;
    uploadOpen = true;
  }

  async function handleSaveChangelog(releaseId: string, changelog: string) {
    actionError = null;
    try {
      await adminMobileReleasesState.saveChangelog(releaseId, changelog);
    } catch (err) {
      actionError =
        err instanceof Error ? err.message : "Nie udało się zapisać opisu zmian.";
      throw err;
    }
  }

  async function confirmDeleteRelease() {
    if (!deleteReleaseTarget) return;
    deleteBusy = true;
    actionError = null;
    try {
      await adminMobileReleasesState.removeRelease(deleteReleaseTarget.id);
      deleteReleaseTarget = null;
    } catch (err) {
      actionError =
        err instanceof Error ? err.message : "Nie udało się usunąć wydania.";
    } finally {
      deleteBusy = false;
    }
  }

  async function confirmDeleteArtifact() {
    if (!deleteArtifactTarget) return;
    deleteBusy = true;
    actionError = null;
    try {
      await adminMobileReleasesState.removeArtifact(
        deleteArtifactTarget.release.id,
        deleteArtifactTarget.artifact.id,
      );
      deleteArtifactTarget = null;
    } catch (err) {
      actionError =
        err instanceof Error ? err.message : "Nie udało się usunąć pliku ABI.";
    } finally {
      deleteBusy = false;
    }
  }
</script>

<section class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5">
  <div class="flex flex-wrap items-start justify-between gap-3">
    <div class="flex flex-col gap-1">
      <div class="flex items-center gap-2">
        <Smartphone size={17} class="text-accent" />
        <h2 class="m-0 text-base font-semibold text-ink">
          Wydania aplikacji mobilnej
        </h2>
      </div>
      <p class="m-0 text-xs text-ink-muted">
        Self-hosted dystrybucja podpisanych plików APK (limit {adminMobileReleasesState.maxUploadMb} MB,
        zajęte: {formatFileSize(adminMobileReleasesState.storage?.total_bytes ?? 0)}).
      </p>
    </div>

    <div class="flex flex-wrap items-center gap-2">
      <Button size="sm" variant="ghost" onclick={() => navigateTo("/app")}>
        <ExternalLink size={14} />
        <span>Strona pobierania</span>
      </Button>
      <Button
        size="sm"
        variant="ghost"
        disabled={adminMobileReleasesState.loading}
        onclick={() => void adminMobileReleasesState.load()}
      >
        <RefreshCw size={14} />
      </Button>
      <Button size="sm" variant="primary" onclick={openNewReleaseModal}>
        <Plus size={14} />
        <span>Opublikuj wydanie</span>
      </Button>
    </div>
  </div>

  {#if actionError || adminMobileReleasesState.error}
    <div
      role="alert"
      class="rounded-md border border-danger/35 bg-danger-soft px-3 py-2 text-xs text-danger"
    >
      {actionError ?? adminMobileReleasesState.error}
    </div>
  {/if}

  {#if adminMobileReleasesState.loading && adminMobileReleasesState.releases.length === 0}
    <p class="m-0 py-8 text-center text-xs text-ink-muted">Ładowanie wydań…</p>
  {:else if adminMobileReleasesState.releases.length === 0}
    <div
      class="flex flex-col items-center gap-3 rounded-md border border-dashed border-line bg-elevated/40 px-5 py-10 text-center"
    >
      <p class="m-0 text-xs text-ink-muted">
        Brak opublikowanych wydań. Wgraj podpisany plik APK, aby udostępnić
        aplikację użytkownikom na stronie <code class="font-mono text-ink">/app</code>.
      </p>
      <Button size="sm" variant="primary" onclick={openNewReleaseModal}>
        <Plus size={14} />
        <span>Opublikuj pierwsze wydanie</span>
      </Button>
    </div>
  {:else}
    <div class="flex flex-col gap-3">
      {#each adminMobileReleasesState.releases as release, idx (release.id)}
        <AdminMobileReleaseCard
          {release}
          isLatest={idx === 0}
          onAttachAbi={openAttachModal}
          onSaveChangelog={handleSaveChangelog}
          onRequestDeleteRelease={(r) => (deleteReleaseTarget = r)}
          onRequestDeleteArtifact={(r, a) =>
            (deleteArtifactTarget = { release: r, artifact: a })}
        />
      {/each}
    </div>
  {/if}
</section>

<MobileReleaseUploadModal
  bind:open={uploadOpen}
  {attachTarget}
  onClose={() => (attachTarget = null)}
/>

<Modal
  open={deleteReleaseTarget !== null}
  title="Usunąć wydanie aplikacji?"
  size="sm"
  dismissible={!deleteBusy}
  onClose={() => (deleteReleaseTarget = null)}
>
  {#if deleteReleaseTarget}
    <p class="m-0">
      Wydanie <strong class="text-ink">v{deleteReleaseTarget.version_name}</strong> (build
      {deleteReleaseTarget.version_code}) oraz wszystkie przypisane pliki APK zostaną
      trwale usunięte z dysku serwera.
    </p>
  {/if}
  {#snippet footer()}
    <Button
      size="sm"
      variant="ghost"
      disabled={deleteBusy}
      onclick={() => (deleteReleaseTarget = null)}
    >
      Anuluj
    </Button>
    <Button
      size="sm"
      variant="danger"
      disabled={deleteBusy}
      onclick={() => void confirmDeleteRelease()}
    >
      Usuń wydanie
    </Button>
  {/snippet}
</Modal>

<Modal
  open={deleteArtifactTarget !== null}
  title="Usunąć plik ABI?"
  size="sm"
  dismissible={!deleteBusy}
  onClose={() => (deleteArtifactTarget = null)}
>
  {#if deleteArtifactTarget}
    <p class="m-0">
      Plik <code class="font-mono text-ink">{deleteArtifactTarget.artifact.abi}</code> z
      wydania <strong class="text-ink">v{deleteArtifactTarget.release.version_name}</strong>
      zostanie trwale usunięty z serwera.
    </p>
  {/if}
  {#snippet footer()}
    <Button
      size="sm"
      variant="ghost"
      disabled={deleteBusy}
      onclick={() => (deleteArtifactTarget = null)}
    >
      Anuluj
    </Button>
    <Button
      size="sm"
      variant="danger"
      disabled={deleteBusy}
      onclick={() => void confirmDeleteArtifact()}
    >
      Usuń plik
    </Button>
  {/snippet}
</Modal>
