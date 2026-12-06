<script lang="ts">
  import { Tag } from "@lucide/svelte";
  import { SegmentedControl } from "@/shared/ui";
  import {
    formatKm,
    formatSignedAscent,
    formatTripsCount,
    sortTagsByMetric,
  } from "../model/dashboardFormat";
  import type { TagSortMetric, TagStat } from "../model/dashboardTypes";

  let {
    tags,
  }: {
    tags: readonly TagStat[];
  } = $props();

  let sortBy = $state<TagSortMetric>("distance");

  const sortOptions = [
    { value: "distance", label: "Dystans" },
    { value: "ascent", label: "Podejścia" },
    { value: "trips", label: "Wycieczki" },
  ] as const;

  let sortedTags = $derived(sortTagsByMetric(tags, sortBy));

  function metricValue(tag: TagStat, m: TagSortMetric): number {
    if (m === "ascent") return tag.ascent_m;
    if (m === "trips") return tag.trip_count;
    return tag.distance_km;
  }

  let maxVal = $derived.by(() => {
    let best = 0;
    for (const t of sortedTags) {
      const v = metricValue(t, sortBy);
      if (v > best) best = v;
    }
    return best;
  });
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex flex-wrap items-center justify-between gap-2">
    <div class="flex items-center gap-2">
      <Tag size={17} class="text-accent" />
      <h2 class="m-0 text-base font-semibold text-ink">Tagi</h2>
    </div>

    {#if tags.length > 1}
      <SegmentedControl
        bind:value={sortBy}
        options={sortOptions}
        size="sm"
        fullWidth={false}
      />
    {/if}
  </div>

  {#if sortedTags.length === 0}
    <div
      class="flex flex-1 flex-col items-center justify-center gap-1.5 rounded-md border border-dashed border-line px-4 py-8 text-center"
    >
      <Tag size={20} class="text-ink-muted" />
      <p class="m-0 text-xs font-medium text-ink">Brak tagów</p>
      <p class="m-0 text-[11px] text-ink-muted">
        Dodaj tagi w szczegółach trasy.
      </p>
    </div>
  {:else}
    <ul class="m-0 flex list-none flex-col gap-3 p-0">
      {#each sortedTags as item (item.tag)}
        {@const val = metricValue(item, sortBy)}
        {@const share = maxVal > 0 ? Math.min(100, (val / maxVal) * 100) : 0}
        <li class="flex flex-col gap-1.5">
          <div class="flex items-baseline justify-between gap-2 text-xs">
            <div class="flex min-w-0 items-baseline gap-2">
              <span class="truncate font-medium text-ink">{item.tag}</span>
              <span
                class="shrink-0 font-mono text-[11px] text-ink-muted tabular-nums"
              >
                {formatTripsCount(item.trip_count)}
              </span>
            </div>
            <div
              class="flex shrink-0 items-baseline gap-2.5 font-mono text-[11px] tabular-nums"
            >
              <span
                class={sortBy === "distance"
                  ? "font-semibold text-ink"
                  : "text-ink-secondary"}
              >
                {formatKm(item.distance_km)}
              </span>
              <span
                class={sortBy === "ascent"
                  ? "font-semibold text-ink"
                  : "text-ink-muted"}
              >
                {formatSignedAscent(item.ascent_m)}
              </span>
            </div>
          </div>
          <div class="h-1.5 w-full overflow-hidden rounded-full bg-elevated">
            <div
              class="h-full rounded-full bg-accent/80 transition-all duration-150"
              style={`width: ${Math.max(share, val > 0 ? 2 : 0)}%`}
            ></div>
          </div>
        </li>
      {/each}
    </ul>
  {/if}
</section>
