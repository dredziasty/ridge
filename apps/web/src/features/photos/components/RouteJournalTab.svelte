<script lang="ts">
  import {
    AlertCircle,
    Camera,
    ImagePlus,
    LoaderCircle,
    MapPin,
    MapPinOff,
    Trash2,
    X,
  } from "@lucide/svelte";
  import { Button, Pressable } from "@/shared/ui";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { resolveJournalDrop } from "../model/photoDrop";
  import {
    formatPhotoDateTime,
    locationSourceLabel,
  } from "../model/photoTypes";
  import { photoState } from "../state/photos.svelte";
  import PhotoGpxMatchBar from "./PhotoGpxMatchBar.svelte";

  let fileInput: HTMLInputElement | undefined = $state();
  let dropHover = $state(false);

  let routeId = $derived(routeState.activeRouteId);
  let canEdit = $derived(routeState.canEditActiveRoute);

  function handleFileInput(e: Event) {
    const input = e.currentTarget as HTMLInputElement;
    if (routeId && input.files && input.files.length > 0) {
      photoState.enqueueUploads(routeId, input.files);
    }
    input.value = "";
  }

  function handleDrop(e: DragEvent) {
    e.preventDefault();
    dropHover = false;
    const files = resolveJournalDrop(
      e,
      e.dataTransfer?.files ?? [],
      Boolean(routeId && canEdit),
    );
    if (routeId && files) {
      photoState.enqueueUploads(routeId, files);
    }
  }
</script>

<input
  bind:this={fileInput}
  type="file"
  accept="image/jpeg,image/png,image/webp"
  multiple
  hidden
  onchange={handleFileInput}
/>

{#if routeId}
  <div class="flex flex-col gap-3">
    {#if canEdit}
      <div
        role="button"
        tabindex="0"
        onclick={() => fileInput?.click()}
        onkeydown={(e) => {
          if (e.key === "Enter" || e.key === " ") {
            e.preventDefault();
            fileInput?.click();
          }
        }}
        ondragover={(e) => {
          e.preventDefault();
          dropHover = true;
        }}
        ondragleave={() => (dropHover = false)}
        ondrop={handleDrop}
        class={[
          "flex flex-col items-center gap-1.5 rounded-md border border-dashed px-3 py-3 text-center transition-colors cursor-pointer",
          dropHover
            ? "border-accent bg-accent-soft/50 text-ink"
            : "border-line bg-elevated/35 text-ink-secondary hover:border-accent/60 hover:bg-elevated/60",
        ]}
      >
        <ImagePlus size={18} class="text-accent" />
        <span class="text-xs font-medium text-ink">
          Dodaj zdjęcia z wycieczki
        </span>
        <span class="text-[10px] leading-snug text-ink-muted">
          JPEG, PNG, WebP · maks. 25 MB
        </span>
      </div>
    {/if}

    {#if canEdit && routeState.hasTrackTimestamps && photoState.photos.some((p) => p.taken_at !== null)}
      <PhotoGpxMatchBar />
    {/if}

    {#if photoState.error}
      <div
        role="alert"
        class="flex items-start gap-2 rounded-md border border-danger/40 bg-danger-soft px-2.5 py-2 text-xs text-danger"
      >
        <span class="flex-1">{photoState.error}</span>
        <Button
          variant="danger-ghost"
          size="icon-xs"
          onclick={() => photoState.clearError()}
          aria-label="Zamknij błąd"
          class="text-danger"
        >
          <X size={13} />
        </Button>
      </div>
    {/if}

    <div class="flex flex-col gap-2">
      <div class="flex items-center justify-between">
        <span
          class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
        >
          Zdjęcia ({photoState.photos.length})
        </span>
        {#if photoState.processingCount > 0}
          <span
            class="inline-flex items-center gap-1 font-mono text-[10px] text-info tabular-nums"
          >
            <LoaderCircle size={10} class="animate-spin" />
            <span>{photoState.processingCount} w tle</span>
          </span>
        {:else if photoState.pinnedPhotos.length > 0}
          <span class="font-mono text-[10px] text-ink-muted tabular-nums">
            {photoState.pinnedPhotos.length} na mapie
          </span>
        {/if}
      </div>

      {#if photoState.isLoading}
        <div
          class="flex items-center justify-center gap-2 py-8 text-xs text-ink-muted"
        >
          <LoaderCircle size={15} class="animate-spin text-accent" />
          <span>Ładowanie zdjęć…</span>
        </div>
      {:else if photoState.photos.length === 0}
        <div
          class="flex flex-col items-center gap-1.5 rounded-md border border-line-subtle bg-elevated/30 px-4 py-6 text-center"
        >
          <Camera size={20} class="text-ink-muted/60" />
          <p class="m-0 text-xs text-ink-secondary">Brak zdjęć dla tej trasy</p>
          {#if canEdit}
            <p class="m-0 text-[11px] text-ink-muted">
              Upuść zdjęcia tutaj lub bezpośrednio na mapę.
            </p>
          {/if}
        </div>
      {:else}
        <div class="grid grid-cols-3 gap-1.5">
          {#each photoState.photos as photo (photo.id)}
            {@const isPinned = photo.lon !== null && photo.lat !== null}
            {@const isHighlighted =
              photoState.hoveredPhotoId === photo.id ||
              photoState.selectedPhotoId === photo.id ||
              photoState.pinningPhotoId === photo.id}
            <div
              role="group"
              class={[
                "group relative aspect-square overflow-hidden rounded-sm border bg-surface transition-all",
                isHighlighted
                  ? "border-accent ring-1 ring-accent"
                  : photo.status === "failed"
                    ? "border-danger/50 bg-danger-soft/35"
                    : "border-line-subtle hover:border-line",
              ]}
              onmouseenter={() => (photoState.hoveredPhotoId = photo.id)}
              onmouseleave={() => {
                if (photoState.hoveredPhotoId === photo.id) {
                  photoState.hoveredPhotoId = null;
                }
              }}
            >
              {#if photo.status === "ready" && photo.thumb_url}
                <Pressable
                  onclick={() => photoState.openLightbox(photo.id)}
                  title={formatPhotoDateTime(photo.taken_at) ||
                    photo.original_filename ||
                    "Otwórz zdjęcie"}
                  class="h-full w-full border-0 bg-transparent p-0"
                >
                  <img
                    src={photo.thumb_url}
                    alt={photo.original_filename || "Zdjęcie z trasy"}
                    loading="lazy"
                    decoding="async"
                    class="h-full w-full object-cover transition-transform duration-200 group-hover:scale-105"
                  />
                </Pressable>
              {:else if photo.status === "failed"}
                <div
                  title={photo.processing_error || "Błąd przetwarzania zdjęcia"}
                  class="flex h-full w-full flex-col items-center justify-center gap-1 p-1.5 text-center"
                >
                  <AlertCircle size={16} class="text-danger" />
                  <span class="line-clamp-2 text-[9px] text-danger">
                    Błąd pliku
                  </span>
                </div>
                {#if canEdit}
                  <Button
                    variant="danger-ghost"
                    size="icon-xs"
                    onclick={() => void photoState.deletePhoto(photo.id)}
                    title="Usuń nieudane zdjęcie"
                    aria-label="Usuń nieudane zdjęcie"
                    class="absolute top-1 right-1 bg-canvas/85 text-danger hover:bg-danger hover:text-white"
                  >
                    <Trash2 size={10} />
                  </Button>
                {/if}
              {:else}
                <div
                  title={`Przetwarzanie: ${photo.original_filename || "zdjęcie"}`}
                  class="flex h-full w-full animate-pulse flex-col items-center justify-center gap-1 bg-elevated/70 p-1.5 text-center"
                >
                  <LoaderCircle size={15} class="animate-spin text-info" />
                  <span class="text-[9px] text-ink-muted">Przetwarzanie…</span>
                </div>
              {/if}

              {#if photo.status !== "failed"}
                {#if isPinned}
                  <span
                    title={locationSourceLabel(photo.location_source)}
                    class="pointer-events-none absolute right-1 bottom-1 flex h-4.5 w-4.5 items-center justify-center rounded-full bg-canvas/85 text-accent shadow-xs"
                  >
                    <MapPin size={10} />
                  </span>
                {:else if canEdit}
                  <Button
                    variant="glass"
                    size="icon-xs"
                    rounded="full"
                    onclick={(e) => {
                      e.stopPropagation();
                      photoState.startPinning(photo.id);
                    }}
                    title="Brak lokalizacji — kliknij, aby przypiąć na mapie"
                    aria-label="Przypnij zdjęcie na mapie"
                    class="absolute right-1 bottom-1 border-warning/60 bg-warning/90 text-canvas shadow-xs transition-transform hover:scale-110 hover:bg-warning"
                  >
                    <MapPinOff size={10} />
                  </Button>
                {/if}
              {/if}
            </div>
          {/each}
        </div>
      {/if}
    </div>
  </div>
{/if}
