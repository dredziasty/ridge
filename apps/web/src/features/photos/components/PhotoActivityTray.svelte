<script lang="ts">
  import { untrack } from "svelte";
  import {
    AlertCircle,
    CheckCircle2,
    ChevronDown,
    Cpu,
    LoaderCircle,
    RotateCw,
    Upload,
    X,
  } from "@lucide/svelte";
  import { Popover } from "@/shared/ui";
  import { formatPolishPlural } from "../model/photoTypes";
  import { photoState } from "../state/photos.svelte";

  let expanded = $state(false);
  let processingBatchTotal = $state(0);
  let lastRouteId: string | null = null;

  let items = $derived(photoState.uploadQueue);
  let totalUploads = $derived(items.length);
  let doneUploads = $derived(items.filter((i) => i.status === "done").length);
  let errorUploads = $derived(items.filter((i) => i.status === "error").length);
  let activeUploads = $derived(photoState.activeUploadCount);
  let processingCount = $derived(photoState.processingCount);

  $effect(() => {
    const routeId = photoState.activeRouteId;
    if (routeId !== lastRouteId) {
      lastRouteId = routeId;
      processingBatchTotal = processingCount;
      return;
    }
    if (processingCount === 0 && activeUploads === 0) {
      processingBatchTotal = 0;
      return;
    }
    const candidate = Math.max(doneUploads, processingCount);
    if (candidate > untrack(() => processingBatchTotal)) {
      processingBatchTotal = candidate;
    }
  });

  let processingTotal = $derived(Math.max(processingBatchTotal, processingCount));
  let processingDone = $derived(
    Math.max(0, processingTotal - processingCount),
  );

  let visible = $derived(totalUploads > 0 || processingCount > 0);
  let isBusy = $derived(activeUploads > 0 || processingCount > 0);

  let progressPct = $derived.by(() => {
    if (activeUploads > 0 && totalUploads > 0) {
      const finished = doneUploads + errorUploads;
      return Math.min(100, Math.round((finished / totalUploads) * 100));
    }
    if (processingCount > 0 && processingTotal > 0) {
      return Math.min(100, Math.round((processingDone / processingTotal) * 100));
    }
    return 100;
  });

  let summaryText = $derived.by(() => {
    if (activeUploads > 0) {
      return `Wysyłanie ${doneUploads}/${totalUploads}`;
    }
    if (processingCount > 0) {
      return `Przetwarzanie ${processingDone}/${processingTotal}`;
    }
    if (errorUploads > 0) {
      return `${doneUploads}/${totalUploads} · ${formatPolishPlural(errorUploads, "błąd", "błędy", "błędów")}`;
    }
    return `Gotowe (${doneUploads})`;
  });

  let compactBadge = $derived.by(() => {
    if (activeUploads > 0) return `${doneUploads}/${totalUploads}`;
    if (processingCount > 0) return `${processingDone}/${processingTotal}`;
    return `${doneUploads}`;
  });

  function dismissFinished() {
    expanded = false;
    photoState.clearFinishedUploads();
  }
</script>

{#snippet statusIcon()}
  {#if activeUploads > 0}
    <Upload size={14} class="shrink-0 text-accent" />
  {:else if processingCount > 0}
    <Cpu size={14} class="shrink-0 text-sky-400" />
  {:else if errorUploads > 0}
    <AlertCircle size={14} class="shrink-0 text-danger" />
  {:else}
    <CheckCircle2 size={14} class="shrink-0 text-emerald-400" />
  {/if}
{/snippet}

{#snippet progressLine()}
  {#if isBusy}
    <span
      role="progressbar"
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={progressPct}
      aria-label={summaryText}
      class="pointer-events-none absolute inset-x-0 bottom-0 h-[3px] bg-white/10"
    >
      <span
        class={[
          "block h-full transition-[width] duration-300 ease-out",
          activeUploads > 0 ? "bg-accent" : "bg-sky-400",
        ]}
        style={`width: ${progressPct}%`}
      ></span>
    </span>
  {/if}
{/snippet}

{#if visible}
  <div class="pointer-events-auto select-none">
    {#if totalUploads > 0}
      <Popover
        bind:open={expanded}
        align="right"
        side="bottom"
        panelClass="w-76 max-w-[calc(100vw-24px)]"
      >
        {#snippet trigger()}
          <div
            class={[
              "relative inline-flex h-10 items-center overflow-hidden rounded-md border shadow-panel backdrop-blur-md transition-colors",
              expanded
                ? "border-accent/50 bg-accent-soft text-accent"
                : "border-line bg-glass text-ink",
            ]}
          >
            <button
              type="button"
              onclick={() => (expanded = !expanded)}
              aria-expanded={expanded}
              title={summaryText}
              class="inline-flex h-full items-center gap-2 px-3 text-xs font-medium transition-colors hover:bg-elevated/70 cursor-pointer"
            >
              {@render statusIcon()}
              <span class="hidden max-w-[180px] truncate tabular-nums sm:inline">
                {summaryText}
              </span>
              <span class="font-mono text-[11px] tabular-nums sm:hidden">
                {compactBadge}
              </span>
              {#if isBusy}
                <span class="hidden font-mono text-[10px] text-ink-muted tabular-nums md:inline">
                  {progressPct}%
                </span>
              {/if}
              <ChevronDown
                size={13}
                class={[
                  "shrink-0 text-ink-muted transition-transform",
                  expanded && "rotate-180",
                ]}
              />
            </button>

            {#if !isBusy}
              <span class="h-4 w-px bg-line-subtle" aria-hidden="true"></span>
              <button
                type="button"
                onclick={dismissFinished}
                title="Zamknij"
                aria-label="Zamknij powiadomienie wysyłania"
                class="flex h-full w-8 items-center justify-center text-ink-muted transition-colors hover:bg-elevated/70 hover:text-ink cursor-pointer"
              >
                <X size={13} />
              </button>
            {/if}

            {@render progressLine()}
          </div>
        {/snippet}

        <div class="flex flex-col gap-2">
          <div class="flex items-center justify-between gap-2">
            <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
              Wysyłanie zdjęć ({doneUploads}/{totalUploads})
            </span>
            {#if processingCount > 0}
              <span class="font-mono text-[10px] text-sky-400 tabular-nums">
                {processingDone}/{processingTotal} gotowe
              </span>
            {:else if !isBusy}
              <button
                type="button"
                onclick={dismissFinished}
                class="text-[11px] text-ink-muted hover:text-ink cursor-pointer"
              >
                Wyczyść
              </button>
            {/if}
          </div>

          <ul class="m-0 flex max-h-56 list-none flex-col gap-1 overflow-y-auto p-0">
            {#each items as item (item.localId)}
              <li
                class="flex items-center gap-2 rounded-xs bg-elevated/55 px-2 py-1 text-[11px]"
              >
                {#if item.status === "uploading"}
                  <LoaderCircle size={12} class="shrink-0 animate-spin text-accent" />
                {:else if item.status === "queued"}
                  <span class="h-2 w-2 shrink-0 rounded-full bg-ink-muted/60"></span>
                {:else if item.status === "done"}
                  <CheckCircle2 size={12} class="shrink-0 text-emerald-400" />
                {:else}
                  <AlertCircle size={12} class="shrink-0 text-danger" />
                {/if}

                <div class="min-w-0 flex-1">
                  <p class="m-0 truncate text-ink">{item.filename}</p>
                  {#if item.error}
                    <p class="m-0 truncate text-[10px] text-danger">{item.error}</p>
                  {/if}
                </div>

                {#if item.status === "error"}
                  <button
                    type="button"
                    onclick={() => photoState.retryUpload(item.localId)}
                    title="Ponów wysyłanie"
                    aria-label={`Ponów ${item.filename}`}
                    class="flex h-5 w-5 shrink-0 items-center justify-center rounded-xs text-ink-muted hover:bg-surface hover:text-ink cursor-pointer"
                  >
                    <RotateCw size={11} />
                  </button>
                {/if}
                {#if item.status === "done" || item.status === "error"}
                  <button
                    type="button"
                    onclick={() => photoState.dismissUploadItem(item.localId)}
                    title="Ukryj"
                    aria-label={`Ukryj ${item.filename}`}
                    class="flex h-5 w-5 shrink-0 items-center justify-center rounded-xs text-ink-muted hover:bg-surface hover:text-ink cursor-pointer"
                  >
                    <X size={11} />
                  </button>
                {/if}
              </li>
            {/each}
          </ul>
        </div>
      </Popover>
    {:else}
      <div
        role="status"
        title={summaryText}
        class="relative inline-flex h-10 items-center gap-2 overflow-hidden rounded-md border border-line bg-glass px-3 text-xs font-medium text-ink shadow-panel backdrop-blur-md"
      >
        {@render statusIcon()}
        <span class="hidden max-w-[180px] truncate tabular-nums sm:inline">
          {summaryText}
        </span>
        <span class="font-mono text-[11px] tabular-nums sm:hidden">
          {compactBadge}
        </span>
        {#if isBusy}
          <span class="hidden font-mono text-[10px] text-ink-muted tabular-nums md:inline">
            {progressPct}%
          </span>
        {/if}
        {@render progressLine()}
      </div>
    {/if}
  </div>
{/if}
