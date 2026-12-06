<script lang="ts">
  import { AlertTriangle, Images, RefreshCw } from "@lucide/svelte";
  import { Badge, Button, StatTile } from "@/shared/ui";
  import { formatBytes } from "../lib/formatters";
  import { adminState } from "../state/admin.svelte";

  interface BreakdownRow {
    id: string;
    label: string;
    files: number;
    bytes: number;
    barClass: string;
  }

  let stats = $derived(adminState.photoStats);

  let inFlightCount = $derived(
    stats ? stats.pending_photos + stats.processing_photos : 0,
  );

  let fileDelta = $derived(
    stats && inFlightCount === 0 ? stats.total_files - stats.tracked_files : 0,
  );

  let breakdownRows = $derived.by((): BreakdownRow[] => {
    if (!stats) return [];
    const rows: BreakdownRow[] = [
      {
        id: "originals",
        label: "Oryginały",
        files: stats.originals.files,
        bytes: stats.originals.bytes,
        barClass: "bg-accent/85",
      },
      {
        id: "display",
        label: "WebP (2048 px)",
        files: stats.display.files,
        bytes: stats.display.bytes,
        barClass: "bg-info/85",
      },
      {
        id: "thumbnails",
        label: "Miniatury (400 px)",
        files: stats.thumbnails.files,
        bytes: stats.thumbnails.bytes,
        barClass: "bg-success/85",
      },
    ];
    if (stats.temp.files > 0) {
      rows.push({
        id: "temp",
        label: "Tymczasowe",
        files: stats.temp.files,
        bytes: stats.temp.bytes,
        barClass: "bg-warning/85",
      });
    }
    if (stats.other.files > 0) {
      rows.push({
        id: "other",
        label: "Inne",
        files: stats.other.files,
        bytes: stats.other.bytes,
        barClass: "bg-ink-muted/80",
      });
    }
    return rows;
  });
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex items-center justify-between gap-2">
    <div class="flex items-center gap-2">
      <Images size={17} class="text-accent" />
      <h2 class="m-0 text-base font-semibold text-ink">Zdjęcia na dysku</h2>
    </div>
    {#if stats}
      <Badge tone="neutral">{stats.storage_dir}</Badge>
    {/if}
  </div>

  {#if stats}
    <div class="grid grid-cols-2 gap-2.5">
      <StatTile label="Rozmiar" value={formatBytes(stats.total_bytes)} />
      <StatTile
        label="Pliki"
        value={stats.total_files.toLocaleString("pl-PL")}
      />
      <StatTile
        label="Zdjęcia"
        value={stats.total_photos.toLocaleString("pl-PL")}
      />
      <StatTile
        label="Trasy"
        value={stats.routes_with_photos.toLocaleString("pl-PL")}
      />
    </div>

    <div class="flex flex-col gap-2 border-t border-line-subtle pt-3">
      <ul class="m-0 flex list-none flex-col gap-2 p-0">
        {#each breakdownRows as row (row.id)}
          {@const share =
            stats.total_bytes > 0
              ? Math.min(100, (row.bytes / stats.total_bytes) * 100)
              : 0}
          <li class="flex flex-col gap-1">
            <div class="flex items-baseline justify-between gap-2 text-xs">
              <span class="truncate text-[12px] text-ink">{row.label}</span>
              <div
                class="flex shrink-0 items-baseline gap-2 font-mono text-[11px] tabular-nums"
              >
                <span class="text-ink-muted">
                  {row.files.toLocaleString("pl-PL")}
                </span>
                <span class="font-medium text-ink">
                  {formatBytes(row.bytes)}
                </span>
              </div>
            </div>
            <div class="h-1 w-full overflow-hidden rounded-full bg-elevated">
              <div
                class={["h-full rounded-full transition-all", row.barClass]}
                style={`width: ${Math.max(share, row.bytes > 0 ? 1.5 : 0)}%`}
              ></div>
            </div>
          </li>
        {/each}
      </ul>
    </div>

    {#if inFlightCount > 0 || stats.failed_photos > 0 || fileDelta !== 0}
      <div class="flex flex-wrap gap-1.5 border-t border-line-subtle pt-3">
        {#if inFlightCount > 0}
          <Badge tone="info">Przetwarzanie: {inFlightCount}</Badge>
        {/if}

        {#if stats.failed_photos > 0}
          <Badge tone="danger">
            <AlertTriangle size={11} />
            Błędy: {stats.failed_photos}
          </Badge>
        {/if}

        {#if fileDelta !== 0}
          <Badge tone="warning">
            <AlertTriangle size={11} />
            Rozbieżność: {fileDelta > 0 ? `+${fileDelta}` : fileDelta}
          </Badge>
        {/if}
      </div>
    {/if}
  {:else if adminState.photoStatsError}
    <div
      class="flex flex-col gap-3 rounded-sm border border-danger/30 bg-danger-soft p-3 text-xs text-danger"
    >
      <p class="m-0">{adminState.photoStatsError}</p>
      <div>
        <Button
          size="sm"
          variant="secondary"
          onclick={() => void adminState.loadPhotoStats()}
          disabled={adminState.photoStatsLoading}
        >
          <RefreshCw
            size={13}
            class={adminState.photoStatsLoading ? "animate-spin" : ""}
          />
          <span>Ponów</span>
        </Button>
      </div>
    </div>
  {:else}
    <p class="m-0 text-xs text-ink-muted">Ładowanie...</p>
  {/if}

  {#if stats}
    <div class="pt-1">
      <Button
        variant="secondary"
        fullWidth
        onclick={() => void adminState.loadPhotoStats()}
        disabled={adminState.photoStatsLoading}
      >
        <RefreshCw
          size={14}
          class={adminState.photoStatsLoading ? "animate-spin" : ""}
        />
        <span>{adminState.photoStatsLoading ? "Odświeżanie..." : "Odśwież"}</span>
      </Button>
    </div>
  {/if}
</section>
