<script lang="ts">
  import {
    formatDuration,
    type RouteHoverPoint,
    type RouteLegStop,
  } from "@/shared/geo/elevation";
  import {
    gradeColorClass,
    PAD_LEFT,
    poiColor,
    type PlottedPoi,
  } from "./chartModel";

  let {
    x,
    placeLeft,
    chartWidth,
    hoverPoint,
    activeHoveredPoi,
    poiLeg,
  }: {
    x: number;
    placeLeft: boolean;
    chartWidth: number;
    hoverPoint: RouteHoverPoint;
    activeHoveredPoi: PlottedPoi | null;
    poiLeg: RouteLegStop | null;
  } = $props();

  let leftPx = $derived(
    placeLeft
      ? Math.max(PAD_LEFT + 4, x - (activeHoveredPoi ? 236 : 168))
      : Math.min(chartWidth - (activeHoveredPoi ? 242 : 164), x + 10),
  );
</script>

<div
  style={`left: ${leftPx}px;`}
  class="pointer-events-none absolute top-2 flex flex-col gap-0.5 rounded-sm border border-line bg-surface/95 px-2 py-1 text-[11px] shadow-panel"
>
  <div class="flex items-center gap-2 font-mono tabular-nums">
    <span class="font-semibold text-ink">
      {Math.round(hoverPoint.elevationM)} m
    </span>
    <span class="text-ink-muted">
      {(hoverPoint.distanceM / 1000).toFixed(2)} km
    </span>
    <span class={gradeColorClass(hoverPoint.gradePct)}>
      {hoverPoint.gradePct >= 0 ? "+" : ""}{hoverPoint.gradePct.toFixed(0)}%
    </span>
  </div>
  {#if activeHoveredPoi}
    <div class="flex items-center gap-1.5 border-t border-line-subtle pt-0.5">
      <span
        class="h-2 w-2 shrink-0 rounded-full"
        style={`background: ${poiColor(activeHoveredPoi.poi.kind)}`}
      ></span>
      <span class="truncate font-semibold text-ink max-w-[155px]">
        {activeHoveredPoi.poi.name}
      </span>
      {#if activeHoveredPoi.poi.elevation_m !== null}
        <span class="font-mono text-[10px] text-ink-muted tabular-nums">
          {activeHoveredPoi.poi.elevation_m} m
        </span>
      {/if}
    </div>
    {#if poiLeg}
      <div class="font-mono text-[10px] text-ink-secondary tabular-nums">
        Odcinek: {(poiLeg.legDistanceM / 1000).toFixed(1)} km · ↗{Math.round(
          poiLeg.legAscentM,
        )} m · {formatDuration(poiLeg.legMinutes)} · {poiLeg.legGotPoints} GOT
      </div>
    {/if}
  {/if}
</div>
