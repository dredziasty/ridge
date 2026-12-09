<script lang="ts">
  import { onMount } from "svelte";
  import {
    ArrowLeft,
    Check,
    Copy,
    Download,
    History,
    LoaderCircle,
    RefreshCw,
    Settings,
    ShieldCheck,
    Smartphone,
  } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Badge, Button, Chip, RidgeLogo } from "@/shared/ui";
  import UserMenu from "@/features/auth/components/UserMenu.svelte";
  import { authState } from "@/features/auth/state/auth.svelte";
  import {
    abiHint,
    abiLabel,
    formatFileSize,
    formatReleaseDate,
  } from "../model/mobileReleaseTypes";
  import { mobileAppState } from "../state/mobileApp.svelte";
  import MobileInstallGuideCard from "./MobileInstallGuideCard.svelte";

  let selectedArtifactId = $state<string | null>(null);
  let copiedKey = $state<"sha" | "url" | null>(null);
  let showHistory = $state(false);

  const serverOrigin = $derived(
    typeof window !== "undefined" ? window.location.origin : "",
  );
  const appPageUrl = $derived(serverOrigin ? `${serverOrigin}/app` : "");

  const activeArtifact = $derived.by(() => {
    const release = mobileAppState.latest;
    if (!release || release.artifacts.length === 0) return null;
    if (selectedArtifactId) {
      const explicit = release.artifacts.find((a) => a.id === selectedArtifactId);
      if (explicit) return explicit;
    }
    return release.recommended_artifact ?? release.artifacts[0] ?? null;
  });

  const olderReleases = $derived.by(() => {
    const latestId = mobileAppState.latest?.id;
    return mobileAppState.history.filter((r) => r.id !== latestId);
  });

  async function copyText(text: string, key: "sha" | "url") {
    if (!text || typeof navigator === "undefined" || !navigator.clipboard) return;
    try {
      await navigator.clipboard.writeText(text);
      copiedKey = key;
      setTimeout(() => {
        if (copiedKey === key) copiedKey = null;
      }, 2000);
    } catch {
      // Clipboard API unavailable in insecure context.
    }
  }

  onMount(() => {
    void mobileAppState.load();
    return mobileAppState.subscribeLive();
  });
</script>

<div class="min-h-screen w-full bg-canvas text-ink">
  <header
    class="sticky top-0 z-10 flex h-13 items-center justify-between gap-3 border-b border-line bg-surface/90 px-4 backdrop-blur-md"
  >
    <div class="flex items-center gap-3">
      <Button size="sm" variant="ghost" onclick={() => navigateTo("/")}>
        <ArrowLeft size={15} />
        <span>Mapa</span>
      </Button>
      <div class="h-5 w-px bg-line-subtle"></div>
      <div
        class="flex h-7 w-7 items-center justify-center rounded-sm bg-accent-soft text-accent"
      >
        <Smartphone size={15} />
      </div>
      <h1 class="m-0 text-sm font-semibold text-ink">
        Ridge · Aplikacja mobilna
      </h1>
    </div>

    <div class="flex items-center gap-1.5">
      {#if authState.isAdmin}
        <Button
          size="sm"
          variant="ghost"
          onclick={async () => {
            await navigateTo("/admin");
            if (typeof window !== "undefined") window.location.hash = "#mobile";
          }}
        >
          <Settings size={14} />
          <span class="hidden sm:inline">Zarządzaj wydaniami</span>
        </Button>
      {/if}
      <UserMenu />
    </div>
  </header>

  <main class="mx-auto flex w-full max-w-5xl flex-col gap-5 px-4 py-6 sm:px-6">
    {#if mobileAppState.loading && !mobileAppState.latest}
      <div
        class="flex flex-col items-center justify-center gap-3 rounded-lg border border-line bg-surface py-16 text-ink-muted"
      >
        <LoaderCircle size={22} class="animate-spin text-accent" />
        <span class="text-xs">Ładowanie dostępnych wydań…</span>
      </div>
    {:else if mobileAppState.error && !mobileAppState.latest}
      <div
        role="alert"
        class="flex flex-col items-center gap-3 rounded-lg border border-danger/35 bg-danger-soft px-6 py-10 text-center"
      >
        <p class="m-0 text-sm font-medium text-danger">{mobileAppState.error}</p>
        <Button size="sm" variant="secondary" onclick={() => void mobileAppState.load()}>
          <RefreshCw size={14} />
          <span>Spróbuj ponownie</span>
        </Button>
      </div>
    {:else if !mobileAppState.latest || !activeArtifact}
      <section
        class="flex flex-col items-center gap-4 rounded-lg border border-line bg-surface px-6 py-14 text-center"
      >
        <RidgeLogo variant="tile" size={48} />
        <div class="flex max-w-md flex-col gap-1.5">
          <h2 class="m-0 text-base font-semibold text-ink">
            Brak opublikowanych wydań aplikacji
          </h2>
          <p class="m-0 text-xs leading-relaxed text-ink-muted">
            Administrator tej instancji Ridge nie opublikował jeszcze pliku instalacyjnego
            Android (APK).
          </p>
        </div>
        {#if authState.isAdmin}
          <Button
            variant="primary"
            size="md"
            onclick={async () => {
              await navigateTo("/admin");
              if (typeof window !== "undefined") window.location.hash = "#mobile";
            }}
          >
            <Settings size={15} />
            <span>Opublikuj pierwsze wydanie w panelu admina</span>
          </Button>
        {/if}
      </section>
    {:else}
      {@const release = mobileAppState.latest}
      <div class="grid grid-cols-1 gap-5 lg:grid-cols-12">
        <section
          class="flex flex-col gap-5 rounded-lg border border-line bg-surface p-5 sm:p-6 lg:col-span-7"
        >
          <div class="flex flex-wrap items-start justify-between gap-3">
            <div class="flex items-center gap-3">
              <RidgeLogo variant="tile" size={44} />
              <div class="flex flex-col gap-0.5">
                <div class="flex flex-wrap items-center gap-2">
                  <h2 class="m-0 text-lg font-semibold tracking-tight text-ink">
                    Ridge na Androida
                  </h2>
                  <Badge tone="accent">v{release.version_name}</Badge>
                </div>
                <span class="font-mono text-xs text-ink-muted tabular-nums">
                  build {release.version_code} · {formatReleaseDate(release.published_at)} · {formatFileSize(activeArtifact.size_bytes)}
                </span>
              </div>
            </div>
          </div>

          {#if release.artifacts.length > 1}
            <div class="flex flex-col gap-2">
              <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
                Architektura urządzenia (ABI)
              </span>
              <div class="flex flex-wrap gap-1.5">
                {#each release.artifacts as artifact (artifact.id)}
                  <Chip
                    active={artifact.id === activeArtifact.id}
                    onclick={() => (selectedArtifactId = artifact.id)}
                  >
                    <span>{abiLabel(artifact.abi)}</span>
                  </Chip>
                {/each}
              </div>
              {#if abiHint(activeArtifact.abi)}
                <span class="text-[11px] text-ink-muted">{abiHint(activeArtifact.abi)}</span>
              {/if}
            </div>
          {/if}

          <div class="flex flex-col gap-2.5">
            <a
              href={mobileAppState.getDownloadUrl(release.id, activeArtifact.id)}
              download={activeArtifact.file_name}
              class="inline-flex h-11 w-full items-center justify-center gap-2 rounded-md bg-accent px-4 text-sm font-semibold text-white no-underline transition-colors hover:bg-accent-hover"
            >
              <Download size={16} />
              <span>Pobierz plik APK ({formatFileSize(activeArtifact.size_bytes)})</span>
            </a>

            <div
              class="flex items-center justify-between gap-2 rounded-md border border-line-subtle bg-elevated/60 px-3 py-2"
            >
              <div class="flex min-w-0 items-center gap-2">
                <ShieldCheck size={14} class="shrink-0 text-success" />
                <span class="shrink-0 text-[11px] font-medium text-ink-secondary">SHA-256</span>
                <code class="truncate font-mono text-[11px] text-ink-muted">
                  {activeArtifact.sha256}
                </code>
              </div>
              <Button
                size="sm"
                variant="ghost"
                onclick={() => void copyText(activeArtifact.sha256, "sha")}
              >
                {#if copiedKey === "sha"}
                  <Check size={13} class="text-success" />
                  <span>Skopiowano</span>
                {:else}
                  <Copy size={13} />
                  <span>Kopiuj</span>
                {/if}
              </Button>
            </div>
          </div>

          <div class="flex flex-col gap-2 border-t border-line-subtle pt-4">
            <h3 class="m-0 text-xs font-semibold uppercase tracking-wider text-ink-muted">
              Co nowego w v{release.version_name}
            </h3>
            {#if release.changelog.trim()}
              <p class="m-0 whitespace-pre-wrap text-[13px] leading-relaxed text-ink-secondary">
                {release.changelog}
              </p>
            {:else}
              <p class="m-0 text-xs text-ink-muted">
                Brak opisu zmian dla tego wydania.
              </p>
            {/if}
          </div>
        </section>

        <MobileInstallGuideCard
          {appPageUrl}
          {serverOrigin}
          copiedUrl={copiedKey === "url"}
          onCopyServerUrl={() => void copyText(serverOrigin, "url")}
        />
      </div>

      {#if olderReleases.length > 0}
        <section class="flex flex-col gap-3 rounded-lg border border-line bg-surface p-5">
          <div class="flex items-center justify-between gap-2">
            <div class="flex items-center gap-2">
              <History size={15} class="text-ink-muted" />
              <h3 class="m-0 text-sm font-semibold text-ink">
                Poprzednie wydania ({olderReleases.length})
              </h3>
            </div>
            <Button
              size="sm"
              variant="ghost"
              onclick={() => (showHistory = !showHistory)}
            >
              <span>{showHistory ? "Ukryj" : "Pokaż"}</span>
            </Button>
          </div>

          {#if showHistory}
            <div class="flex flex-col divide-y divide-line-subtle">
              {#each olderReleases as item (item.id)}
                {@const primary = item.recommended_artifact ?? item.artifacts[0]}
                <div class="flex flex-wrap items-center justify-between gap-3 py-3">
                  <div class="flex min-w-0 flex-col gap-0.5">
                    <div class="flex items-center gap-2">
                      <span class="text-xs font-semibold text-ink">v{item.version_name}</span>
                      <span class="font-mono text-[11px] text-ink-muted tabular-nums">
                        build {item.version_code} · {formatReleaseDate(item.published_at)}
                      </span>
                    </div>
                    {#if item.changelog.trim()}
                      <p class="m-0 line-clamp-2 text-xs text-ink-muted">{item.changelog}</p>
                    {/if}
                  </div>
                  {#if primary}
                    <a
                      href={mobileAppState.getDownloadUrl(item.id, primary.id)}
                      download={primary.file_name}
                      class="inline-flex h-8 items-center gap-1.5 rounded-sm border border-line bg-elevated px-2.5 text-xs font-medium text-ink no-underline transition-colors hover:border-accent/50 hover:text-accent"
                    >
                      <Download size={13} />
                      <span>{primary.abi} · {formatFileSize(primary.size_bytes)}</span>
                    </a>
                  {/if}
                </div>
              {/each}
            </div>
          {/if}
        </section>
      {/if}
    {/if}
  </main>
</div>
