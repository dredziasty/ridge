<script lang="ts">
  import {
    Clock,
    Download,
    MapPin,
    MapPinOff,
    Navigation,
    Trash2,
    X,
  } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import { mapState } from "@/features/map/state/map.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import {
    formatBytesCompact,
    formatPhotoDateTime,
    locationSourceLabel,
  } from "../model/photoTypes";
  import { photoState } from "../state/photos.svelte";
  import PhotoLightboxStage from "./PhotoLightboxStage.svelte";

  let syncedPhotoId: string | null = null;
  let isDeleting = $state(false);
  let confirmDelete = $state(false);
  let showInfoPanel = $state(true);
  let isFullscreen = $state(false);

  let modalEl: HTMLDivElement | undefined = $state();
  let stageRef: ReturnType<typeof PhotoLightboxStage> | undefined = $state();

  let photo = $derived(photoState.selectedPhoto);
  let canEdit = $derived(routeState.canEditActiveRoute);
  let readyPhotos = $derived(
    photoState.photos.filter((p) => p.status === "ready"),
  );
  let photoIndex = $derived(
    photo ? readyPhotos.findIndex((p) => p.id === photo.id) : -1,
  );

  $effect(() => {
    const id = photo?.id ?? null;
    if (id === syncedPhotoId) return;
    syncedPhotoId = id;
    confirmDelete = false;
  });

  $effect(() => {
    const syncFs = () => {
      isFullscreen = Boolean(document.fullscreenElement);
    };
    document.addEventListener("fullscreenchange", syncFs);
    return () => document.removeEventListener("fullscreenchange", syncFs);
  });

  $effect(() => {
    if (!photo && document.fullscreenElement) {
      void document.exitFullscreen().catch(() => undefined);
    }
  });

  function toggleFullscreen() {
    if (document.fullscreenElement) {
      void document.exitFullscreen().catch(() => undefined);
    } else if (modalEl?.requestFullscreen) {
      void modalEl.requestFullscreen().catch(() => undefined);
    }
  }

  function handleKeyDown(e: KeyboardEvent) {
    if (!photo) return;
    const target = e.target as HTMLElement | null;
    const isTyping =
      target?.tagName === "INPUT" || target?.tagName === "TEXTAREA";

    if (e.key === "Escape") {
      e.preventDefault();
      e.stopPropagation();
      photoState.closeLightbox();
      return;
    }
    if (isTyping) return;

    if (e.key === "ArrowLeft") {
      e.preventDefault();
      photoState.stepLightbox(-1);
    } else if (e.key === "ArrowRight") {
      e.preventDefault();
      photoState.stepLightbox(1);
    } else if (e.key === "+" || e.key === "=") {
      e.preventDefault();
      stageRef?.zoomIn();
    } else if (e.key === "-") {
      e.preventDefault();
      stageRef?.zoomOut();
    } else if (e.key === "0") {
      e.preventDefault();
      stageRef?.resetZoom();
    } else if (e.key.toLowerCase() === "i") {
      e.preventDefault();
      showInfoPanel = !showInfoPanel;
    } else if (e.key.toLowerCase() === "f") {
      e.preventDefault();
      toggleFullscreen();
    }
  }

  function flyToPhoto() {
    if (!photo || photo.lon === null || photo.lat === null) return;
    mapState.flyTo(photo.lon, photo.lat, 15);
    photoState.closeLightbox();
  }

  async function clearPin() {
    if (!photo || !canEdit) return;
    await photoState.updatePhoto(photo.id, { clear_location: true });
  }

  async function handleDelete() {
    if (!photo || !canEdit || isDeleting) return;
    if (!confirmDelete) {
      confirmDelete = true;
      return;
    }
    isDeleting = true;
    try {
      await photoState.deletePhoto(photo.id);
      confirmDelete = false;
    } finally {
      isDeleting = false;
    }
  }
</script>

<svelte:window onkeydown={handleKeyDown} />

{#if photo && photo.url}
  <div
    role="dialog"
    aria-modal="true"
    aria-label={photo.original_filename || "Podgląd zdjęcia"}
    class="fixed inset-0 z-50 flex items-center justify-center bg-black/85 p-2 backdrop-blur-sm md:p-4"
  >
    <button
      type="button"
      aria-label="Zamknij podgląd"
      onclick={() => photoState.closeLightbox()}
      class="absolute inset-0 cursor-default border-0 bg-transparent"
    ></button>

    <div
      bind:this={modalEl}
      class={[
        "relative z-10 flex flex-col overflow-hidden bg-surface shadow-2xl md:flex-row",
        isFullscreen
          ? "h-screen w-screen rounded-none border-0"
          : "h-[94vh] w-[96vw] max-w-[1720px] rounded-lg border border-line",
      ]}
    >
      <PhotoLightboxStage
        bind:this={stageRef}
        src={photo.url}
        alt={photo.original_filename || "Zdjęcie z wycieczki"}
        photoId={photo.id}
        naturalWidth={photo.width}
        naturalHeight={photo.height}
        {photoIndex}
        totalCount={readyPhotos.length}
        {showInfoPanel}
        {isFullscreen}
        onPrev={() => photoState.stepLightbox(-1)}
        onNext={() => photoState.stepLightbox(1)}
        onToggleInfoPanel={() => (showInfoPanel = !showInfoPanel)}
        onToggleFullscreen={toggleFullscreen}
      />

      {#if !showInfoPanel}
        <button
          type="button"
          onclick={() => photoState.closeLightbox()}
          aria-label="Zamknij podgląd"
          title="Zamknij (Esc)"
          class="absolute top-3 right-3 z-20 flex h-9 w-9 items-center justify-center rounded-full border border-line bg-glass text-ink shadow-md transition-colors hover:bg-elevated cursor-pointer"
        >
          <X size={16} />
        </button>
      {/if}

      {#if showInfoPanel}
        <div
          class="flex max-h-[42vh] w-full shrink-0 flex-col gap-3 overflow-y-auto border-t border-line-subtle bg-surface p-4 md:max-h-none md:w-76 md:border-t-0 md:border-l"
        >
          <div class="flex items-start justify-between gap-2">
            <div class="min-w-0">
              <h3 class="m-0 truncate text-sm font-semibold text-ink">
                {photo.original_filename || "Zdjęcie z trasy"}
              </h3>
              <p class="m-0 text-[11px] text-ink-muted">
                {photo.width}×{photo.height} · WebP {formatBytesCompact(photo.size_bytes)}
                {#if photo.uploader_display_name}
                  · {photo.uploader_display_name}
                {/if}
              </p>
            </div>
            <button
              type="button"
              onclick={() => photoState.closeLightbox()}
              aria-label="Zamknij"
              title="Zamknij (Esc)"
              class="flex h-7 w-7 shrink-0 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
            >
              <X size={15} />
            </button>
          </div>

          <div class="flex flex-col gap-1.5 rounded-md border border-line-subtle bg-elevated/45 p-2.5 text-xs">
            {#if photo.taken_at}
              <div class="flex items-center gap-1.5 text-ink-secondary">
                <Clock size={13} class="shrink-0 text-ink-muted" />
                <span>{formatPhotoDateTime(photo.taken_at)}</span>
              </div>
            {/if}
            <div class="flex items-center gap-1.5 text-ink-secondary">
              <MapPin
                size={13}
                class={photo.lon !== null ? "shrink-0 text-accent" : "shrink-0 text-ink-muted"}
              />
              <span>{locationSourceLabel(photo.location_source)}</span>
            </div>
            {#if photo.lon !== null && photo.lat !== null}
              <p class="m-0 pl-5 font-mono text-[11px] text-ink-muted tabular-nums">
                {photo.lat.toFixed(5)}, {photo.lon.toFixed(5)}
              </p>
            {/if}
          </div>

          <div class="mt-auto flex flex-col gap-1.5 border-t border-line-subtle pt-3">
            {#if photo.lon !== null && photo.lat !== null}
              <Button size="sm" variant="secondary" fullWidth onclick={flyToPhoto}>
                <Navigation size={13} />
                <span>Pokaż na mapie</span>
              </Button>
            {/if}

            {#if canEdit}
              <div class="flex gap-1.5">
                <Button
                  size="sm"
                  variant="secondary"
                  class="flex-1"
                  onclick={() => photoState.startPinning(photo.id)}
                >
                  <MapPin size={13} />
                  <span>{photo.lon !== null ? "Przesuń pin" : "Przypnij na mapie"}</span>
                </Button>
                {#if photo.lon !== null}
                  <Button
                    size="sm"
                    variant="ghost"
                    onclick={() => void clearPin()}
                    title="Usuń przypięcie z mapy"
                    aria-label="Usuń przypięcie z mapy"
                  >
                    <MapPinOff size={13} />
                  </Button>
                {/if}
              </div>
            {/if}

            {#if photo.original_url}
              <a
                href={photo.original_url}
                download={photo.original_filename || undefined}
                class="inline-flex h-8 w-full items-center justify-center gap-1.5 rounded-sm border border-line bg-elevated px-3 text-xs font-medium text-ink no-underline transition-colors hover:border-accent/60 hover:bg-hover"
              >
                <Download size={13} />
                <span>
                  Pobierz oryginał
                  {#if photo.original_size_bytes}
                    ({formatBytesCompact(photo.original_size_bytes)})
                  {/if}
                </span>
              </a>
            {/if}

            {#if canEdit}
              <Button
                size="sm"
                variant={confirmDelete ? "danger" : "ghost"}
                fullWidth
                disabled={isDeleting}
                onclick={() => void handleDelete()}
              >
                <Trash2 size={13} />
                <span>
                  {#if isDeleting}
                    Usuwanie…
                  {:else if confirmDelete}
                    Potwierdź usunięcie zdjęcia
                  {:else}
                    Usuń zdjęcie
                  {/if}
                </span>
              </Button>
            {/if}
          </div>
        </div>
      {/if}
    </div>
  </div>
{/if}
