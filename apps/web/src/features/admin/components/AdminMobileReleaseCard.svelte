<script lang="ts">
  import { Pencil, Plus, Trash2 } from "@lucide/svelte";
  import { Badge, Button } from "@/shared/ui";
  import {
    formatFileSize,
    formatReleaseDate,
    type MobileRelease,
    type MobileReleaseArtifact,
  } from "@/features/mobile-app/model/mobileReleaseTypes";

  interface Props {
    release: MobileRelease;
    isLatest: boolean;
    onAttachAbi: (release: MobileRelease) => void;
    onSaveChangelog: (releaseId: string, changelog: string) => Promise<void>;
    onRequestDeleteRelease: (release: MobileRelease) => void;
    onRequestDeleteArtifact: (
      release: MobileRelease,
      artifact: MobileReleaseArtifact,
    ) => void;
  }

  let {
    release,
    isLatest,
    onAttachAbi,
    onSaveChangelog,
    onRequestDeleteRelease,
    onRequestDeleteArtifact,
  }: Props = $props();

  let editing = $state(false);
  let draftChangelog = $state("");
  let saving = $state(false);

  function startEdit() {
    draftChangelog = release.changelog;
    editing = true;
  }

  async function save() {
    saving = true;
    try {
      await onSaveChangelog(release.id, draftChangelog);
      editing = false;
    } finally {
      saving = false;
    }
  }
</script>

<article
  class="flex flex-col gap-3 rounded-md border border-line-subtle bg-elevated/40 p-4"
>
  <div class="flex flex-wrap items-start justify-between gap-2">
    <div class="flex flex-col gap-0.5">
      <div class="flex flex-wrap items-center gap-2">
        <strong class="text-sm font-semibold text-ink">
          v{release.version_name}
        </strong>
        <span class="font-mono text-xs text-ink-muted tabular-nums">
          build {release.version_code}
        </span>
        {#if isLatest}
          <Badge tone="accent">Najnowsze</Badge>
        {/if}
        <Badge tone="neutral">{release.platform}</Badge>
      </div>
      <span class="text-[11px] text-ink-muted">
        Opublikowano {formatReleaseDate(release.published_at)}
        {#if release.published_by_name}
          · {release.published_by_name}
        {:else}
          · CLI / token
        {/if}
      </span>
    </div>

    <div class="flex items-center gap-1.5">
      {#if release.artifacts.length < 4}
        <Button size="sm" variant="ghost" onclick={() => onAttachAbi(release)}>
          <Plus size={13} />
          <span>Dodaj ABI</span>
        </Button>
      {/if}
      <Button size="sm" variant="ghost" onclick={startEdit}>
        <Pencil size={13} />
        <span>Opis</span>
      </Button>
      <Button
        size="sm"
        variant="danger"
        onclick={() => onRequestDeleteRelease(release)}
      >
        <Trash2 size={13} />
      </Button>
    </div>
  </div>

  {#if editing}
    <div class="flex flex-col gap-2">
      <textarea
        bind:value={draftChangelog}
        rows="3"
        class="w-full resize-y rounded-sm border border-line bg-surface px-2.5 py-2 text-xs text-ink outline-none focus:border-accent"
      ></textarea>
      <div class="flex items-center justify-end gap-2">
        <Button
          size="sm"
          variant="ghost"
          disabled={saving}
          onclick={() => (editing = false)}
        >
          Anuluj
        </Button>
        <Button
          size="sm"
          variant="primary"
          disabled={saving}
          onclick={() => void save()}
        >
          Zapisz opis
        </Button>
      </div>
    </div>
  {:else if release.changelog.trim()}
    <p class="m-0 whitespace-pre-wrap text-xs leading-relaxed text-ink-secondary">
      {release.changelog}
    </p>
  {/if}

  <div class="flex flex-col gap-1.5 border-t border-line-subtle pt-2.5">
    {#each release.artifacts as artifact (artifact.id)}
      <div
        class="flex flex-wrap items-center justify-between gap-2 rounded-sm border border-line-subtle bg-surface px-3 py-2 text-xs"
      >
        <div class="flex min-w-0 flex-wrap items-center gap-2">
          <Badge tone="neutral">{artifact.abi}</Badge>
          <span class="font-mono text-[11px] text-ink">
            {formatFileSize(artifact.size_bytes)}
          </span>
          <code class="truncate font-mono text-[10px] text-ink-muted">
            sha256: {artifact.sha256.slice(0, 16)}…
          </code>
        </div>

        {#if release.artifacts.length > 1}
          <Button
            size="sm"
            variant="ghost"
            onclick={() => onRequestDeleteArtifact(release, artifact)}
          >
            <Trash2 size={12} />
            <span>Usuń ABI</span>
          </Button>
        {/if}
      </div>
    {/each}
  </div>
</article>
