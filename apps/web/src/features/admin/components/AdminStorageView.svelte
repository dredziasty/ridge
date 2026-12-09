<script lang="ts">
  import { HardDrive } from "@lucide/svelte";
  import { formatBytes } from "../lib/formatters";
  import { adminState } from "../state/admin.svelte";
  import { adminMobileReleasesState } from "../state/adminMobileReleases.svelte";
  import AdminCacheSection from "./AdminCacheSection.svelte";
  import AdminDatabaseSection from "./AdminDatabaseSection.svelte";
  import AdminPhotosSection from "./AdminPhotosSection.svelte";

  interface StorageSlice {
    id: string;
    label: string;
    bytes: number;
    dotClass: string;
    barClass: string;
  }

  let photosBytes = $derived(adminState.photoStats?.total_bytes ?? 0);
  let releasesBytes = $derived(adminMobileReleasesState.storage?.total_bytes ?? 0);
  let cacheBytes = $derived(adminState.cacheStats?.disk_bytes ?? 0);
  let dbBytes = $derived(adminState.dbStats?.total_bytes ?? 0);
  let totalDiskBytes = $derived(photosBytes + releasesBytes + cacheBytes + dbBytes);

  let anyLoaded = $derived(
    adminState.photoStats !== null ||
      adminMobileReleasesState.storage !== null ||
      adminState.cacheStats !== null ||
      adminState.dbStats !== null,
  );

  let slices = $derived<StorageSlice[]>([
    {
      id: "photos",
      label: "Zdjęcia",
      bytes: photosBytes,
      dotClass: "bg-accent",
      barClass: "bg-accent",
    },
    {
      id: "releases",
      label: "Wydania mobilne",
      bytes: releasesBytes,
      dotClass: "bg-warning",
      barClass: "bg-warning",
    },
    {
      id: "cache",
      label: "Cache",
      bytes: cacheBytes,
      dotClass: "bg-info",
      barClass: "bg-info",
    },
    {
      id: "database",
      label: "PostgreSQL",
      bytes: dbBytes,
      dotClass: "bg-success",
      barClass: "bg-success",
    },
  ]);

  function sharePercent(bytes: number): number {
    if (totalDiskBytes <= 0) return 0;
    return (bytes / totalDiskBytes) * 100;
  }
</script>

<div class="flex flex-col gap-5">
  <section
    class="flex flex-col gap-3 rounded-lg border border-line bg-surface px-5 py-4"
  >
    <div class="flex items-center justify-between gap-2">
      <div class="flex items-center gap-2">
        <HardDrive size={17} class="text-accent" />
        <h2 class="m-0 text-base font-semibold text-ink">Zasoby i dysk</h2>
      </div>
      {#if anyLoaded}
        <strong class="font-mono text-sm font-semibold text-ink tabular-nums">
          {formatBytes(totalDiskBytes)}
        </strong>
      {/if}
    </div>

    {#if anyLoaded}
      <div
        class="flex h-2 w-full overflow-hidden rounded-full bg-elevated"
        aria-label="Proporcje zużycia dysku"
      >
        {#each slices as slice (slice.id)}
          {@const pct = sharePercent(slice.bytes)}
          {#if pct > 0}
            <div
              class={["h-full transition-all", slice.barClass]}
              style={`width: ${Math.max(pct, 1.5)}%`}
              title={`${slice.label}: ${formatBytes(slice.bytes)} (${pct.toFixed(1)}%)`}
            ></div>
          {/if}
        {/each}
      </div>

      <div class="flex flex-wrap items-center gap-x-4 gap-y-1 text-xs">
        {#each slices as slice (slice.id)}
          {@const pct = sharePercent(slice.bytes)}
          <div class="flex items-center gap-1.5">
            <span class={["h-2 w-2 rounded-full", slice.dotClass]}></span>
            <span class="text-ink-secondary">{slice.label}</span>
            <span class="font-mono text-[11px] text-ink-muted tabular-nums">
              {formatBytes(slice.bytes)} ({pct.toFixed(0)}%)
            </span>
          </div>
        {/each}
      </div>
    {:else}
      <p class="m-0 text-xs text-ink-muted">Ładowanie...</p>
    {/if}
  </section>

  <div class="grid grid-cols-1 items-start gap-5 xl:grid-cols-2">
    <div class="flex flex-col gap-5">
      <AdminPhotosSection />
      <AdminCacheSection />
    </div>

    <AdminDatabaseSection />
  </div>
</div>
