<script lang="ts">
  import { Calendar, ChartColumn } from "@lucide/svelte";
  import { Badge, SegmentedControl } from "@/shared/ui";
  import {
    formatInteger,
    formatKm,
    formatSignedAscent,
    formatTripsCount,
  } from "../model/dashboardFormat";
  import type {
    TimelineBucket,
    TimelineGranularity,
    TimelineMetric,
  } from "../model/dashboardTypes";

  let {
    buckets,
    granularity,
    selectedYear,
    undatedCount,
    onSelectYear,
  }: {
    buckets: readonly TimelineBucket[];
    granularity: TimelineGranularity;
    selectedYear: number | null;
    undatedCount: number;
    onSelectYear?: (year: number) => void;
  } = $props();

  let metric = $state<TimelineMetric>("distance");
  let hoveredKey = $state<string | null>(null);

  const metricOptions = [
    { value: "distance", label: "Dystans" },
    { value: "ascent", label: "Podejścia" },
    { value: "trips", label: "Wycieczki" },
  ] as const;

  function bucketValue(bucket: TimelineBucket, m: TimelineMetric): number {
    if (m === "ascent") return bucket.ascent_m;
    if (m === "trips") return bucket.trip_count;
    return bucket.distance_km;
  }

  let maxVal = $derived.by(() => {
    let best = 0;
    for (const b of buckets) {
      const v = bucketValue(b, metric);
      if (v > best) best = v;
    }
    return best;
  });

  let hasAnyData = $derived(buckets.some((b) => b.trip_count > 0));

  let hoveredBucket = $derived(
    hoveredKey ? (buckets.find((b) => b.key === hoveredKey) ?? null) : null,
  );

  let chartTitle = $derived(
    granularity === "month" && selectedYear !== null
      ? `Aktywność · ${selectedYear}`
      : "Aktywność po latach",
  );

  function handleBucketClick(bucket: TimelineBucket) {
    if (granularity !== "year" || !onSelectYear) return;
    const parsed = Number.parseInt(bucket.key, 10);
    if (Number.isFinite(parsed)) {
      onSelectYear(parsed);
    }
  }
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex flex-wrap items-center justify-between gap-3">
    <div class="flex flex-wrap items-center gap-2">
      <ChartColumn size={17} class="text-accent" />
      <h2 class="m-0 text-base font-semibold text-ink">{chartTitle}</h2>
      {#if selectedYear === null && undatedCount > 0}
        <Badge tone="neutral">{undatedCount} bez daty</Badge>
      {/if}
    </div>

    <div class="flex flex-wrap items-center gap-3">
      {#if hoveredBucket}
        <div
          class="flex items-center gap-2 font-mono text-[11px] text-ink-secondary tabular-nums"
        >
          <span class="font-semibold text-ink">{hoveredBucket.label}</span>
          <span>{formatKm(hoveredBucket.distance_km)}</span>
          <span>{formatSignedAscent(hoveredBucket.ascent_m)}</span>
          <span class="text-ink-muted">
            {formatTripsCount(hoveredBucket.trip_count)}
          </span>
        </div>
      {/if}

      <SegmentedControl
        bind:value={metric}
        options={metricOptions}
        size="sm"
        fullWidth={false}
      />
    </div>
  </div>

  {#if !hasAnyData}
    <div
      class="flex flex-col items-center gap-1.5 rounded-md border border-dashed border-line px-4 py-8 text-center"
    >
      <Calendar size={20} class="text-ink-muted" />
      <p class="m-0 text-xs font-medium text-ink">Brak wycieczek z datą</p>
      <p class="m-0 text-[11px] text-ink-muted">
        Ustaw datę wycieczki w szczegółach trasy.
      </p>
    </div>
  {:else}
    <div class="relative pt-2">
      <div
        class="pointer-events-none absolute inset-x-0 top-2 bottom-7 flex flex-col justify-between"
        aria-hidden="true"
      >
        <div class="border-t border-dashed border-line-subtle"></div>
        <div class="border-t border-dashed border-line-subtle"></div>
        <div class="border-t border-line-subtle"></div>
      </div>

      <div
        class="relative grid h-48 items-end gap-1.5 sm:gap-2"
        style={`grid-template-columns: repeat(${buckets.length}, minmax(0, 1fr));`}
      >
        {#each buckets as bucket (bucket.key)}
          {@const val = bucketValue(bucket, metric)}
          {@const ratio = maxVal > 0 ? val / maxVal : 0}
          {@const heightPct = val > 0 ? Math.max(6, Math.round(ratio * 100)) : 0}
          {@const isPeak = val > 0 && val === maxVal}
          {@const isHovered = hoveredKey === bucket.key}
          {@const isClickable = granularity === "year" && Boolean(onSelectYear)}
          <button
            type="button"
            disabled={!isClickable}
            onclick={() => handleBucketClick(bucket)}
            onpointerenter={() => (hoveredKey = bucket.key)}
            onpointerleave={() => {
              if (hoveredKey === bucket.key) hoveredKey = null;
            }}
            onfocus={() => (hoveredKey = bucket.key)}
            onblur={() => {
              if (hoveredKey === bucket.key) hoveredKey = null;
            }}
            title={isClickable
              ? `Pokaż miesiące ${bucket.label}`
              : `${bucket.label}: ${formatKm(bucket.distance_km)}, ${formatSignedAscent(bucket.ascent_m)}`}
            aria-label={`${bucket.label}: ${formatKm(bucket.distance_km)}, ${formatSignedAscent(bucket.ascent_m)}, ${formatTripsCount(bucket.trip_count)}`}
            class={[
              "group flex h-full flex-col items-center justify-end gap-1.5 rounded-sm px-0.5 outline-none focus-visible:ring-1 focus-visible:ring-accent",
              isClickable ? "cursor-pointer" : "cursor-default",
            ]}
          >
            <div class="flex h-full w-full items-end justify-center pt-5">
              {#if val > 0}
                <div
                  class={[
                    "relative w-full max-w-12 rounded-t-[4px] transition-all duration-150",
                    isPeak
                      ? "bg-accent"
                      : isHovered
                        ? "bg-accent-hover"
                        : "bg-accent/65 group-hover:bg-accent/90",
                  ]}
                  style={`height: ${heightPct}%;`}
                >
                  <span
                    class="pointer-events-none absolute -top-4.5 left-1/2 hidden -translate-x-1/2 whitespace-nowrap font-mono text-[10px] text-ink-muted tabular-nums sm:inline"
                  >
                    {metric === "trips"
                      ? formatInteger(val)
                      : metric === "ascent"
                        ? `+${formatInteger(val)}`
                        : formatInteger(Math.round(val))}
                  </span>
                </div>
              {:else}
                <div class="h-0.5 w-full max-w-10 rounded-full bg-elevated"></div>
              {/if}
            </div>

            <span
              class={[
                "font-mono text-[11px] transition-colors",
                isHovered || isPeak ? "font-semibold text-ink" : "text-ink-muted",
              ]}
            >
              {bucket.label}
            </span>
          </button>
        {/each}
      </div>
    </div>
  {/if}
</section>
