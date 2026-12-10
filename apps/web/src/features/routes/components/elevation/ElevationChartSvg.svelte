<script lang="ts">
  import type { RouteLegStop } from "@/shared/geo/elevation";
  import { routeState } from "../../state/routes.svelte";
  import {
    buildChartGeometry,
    buildPlottedPois,
    CHART_HEIGHT,
    findActiveHoveredPoi,
    PAD_LEFT,
    PAD_RIGHT,
    PAD_TOP,
    PLOT_H,
    poiColor,
    poiKindLabel,
  } from "./chartModel";
  import ElevationHoverTooltip from "./ElevationHoverTooltip.svelte";

  let {
    legsById,
    onFocusPoi,
  }: {
    legsById: Map<string, RouteLegStop>;
    onFocusPoi: (poi: { lon?: number; lat?: number }) => void;
  } = $props();

  let chartWidth = $state(600);
  let svgEl: SVGSVGElement | undefined = $state();
  let draggingHandle = $state<"start" | "end" | null>(null);

  let profile = $derived(routeState.elevationProfile);
  let routeColor = $derived(routeState.routeColor);
  let trimRange = $derived(routeState.trimRangeM);
  let totalDistM = $derived(routeState.totalReferenceDistanceM);
  let plotW = $derived(Math.max(80, chartWidth - PAD_LEFT - PAD_RIGHT));
  let chartGeometry = $derived(buildChartGeometry(profile, plotW));

  let hoverCoords = $derived.by(() => {
    const hp = routeState.hoverPoint;
    const geo = chartGeometry;
    if (!hp || !geo) return null;
    const x = PAD_LEFT + (hp.distanceM / geo.totalDistM) * plotW;
    const y = PAD_TOP + (1 - (hp.elevationM - geo.yMin) / geo.ySpan) * PLOT_H;
    return { x, y, placeLeft: x > PAD_LEFT + plotW * 0.68, hp };
  });

  let trimHandles = $derived.by(() => {
    const geo = chartGeometry;
    if (!trimRange || !geo) return null;
    return {
      startX: PAD_LEFT + (trimRange[0] / geo.totalDistM) * plotW,
      endX: PAD_LEFT + (trimRange[1] / geo.totalDistM) * plotW,
    };
  });

  let plottedPois = $derived(
    buildPlottedPois(
      chartGeometry,
      profile,
      routeState.routeProfilePlaces,
      routeState.cumulativeDistancesM.at(-1) ?? 0,
      plotW,
    ),
  );

  let activeHoveredPoi = $derived(
    draggingHandle
      ? null
      : findActiveHoveredPoi(
          plottedPois,
          routeState.hoveredPoiId,
          hoverCoords?.x ?? null,
        ),
  );

  function clientXToDistM(clientX: number): number | null {
    if (!svgEl) return null;
    const total = chartGeometry?.totalDistM ?? totalDistM;
    if (total <= 0) return null;
    const rect = svgEl.getBoundingClientRect();
    const frac = Math.max(0, Math.min(1, (clientX - rect.left - PAD_LEFT) / plotW));
    return frac * total;
  }

  function handlePointerMove(e: PointerEvent) {
    if (draggingHandle && trimRange) {
      const dist = clientXToDistM(e.clientX);
      if (dist === null) return;
      if (draggingHandle === "start") {
        routeState.setTrimRange(dist, trimRange[1]);
      } else {
        routeState.setTrimRange(trimRange[0], dist);
      }
      routeState.hoverDistanceM = dist;
      return;
    }
    if (!svgEl || !chartGeometry) return;
    const dist = clientXToDistM(e.clientX);
    if (dist !== null) routeState.hoverDistanceM = dist;
  }

  function handlePointerUp(e: PointerEvent) {
    if (!draggingHandle) return;
    draggingHandle = null;
    if (svgEl?.hasPointerCapture(e.pointerId)) {
      svgEl.releasePointerCapture(e.pointerId);
    }
  }

  function startTrimHandleDrag(handle: "start" | "end", e: PointerEvent) {
    e.stopPropagation();
    draggingHandle = handle;
    svgEl?.setPointerCapture(e.pointerId);
  }

  function handlePointerLeave() {
    if (draggingHandle) return;
    routeState.hoverDistanceM = null;
  }
</script>

{#snippet trimHandle(
  handle: "start" | "end",
  x: number,
  color: string,
  label: string,
  valueM: number,
  maxM: number,
)}
  <g
    role="slider"
    tabindex="0"
    aria-label={label}
    aria-valuemin={0}
    aria-valuemax={Math.round(maxM)}
    aria-valuenow={Math.round(valueM)}
    class="cursor-ew-resize"
    onpointerdown={(e) => startTrimHandleDrag(handle, e)}
  >
    <line x1={x} y1={PAD_TOP} x2={x} y2={PAD_TOP + PLOT_H} stroke={color} stroke-width="2" />
    <rect x={x - 7} y={PAD_TOP + PLOT_H / 2 - 12} width="14" height="24" rx="4" fill={color} stroke="var(--color-canvas)" stroke-width="1.5" />
    <line x1={x - 2} y1={PAD_TOP + PLOT_H / 2 - 5} x2={x - 2} y2={PAD_TOP + PLOT_H / 2 + 5} stroke="#ffffff" stroke-width="1.2" />
    <line x1={x + 2} y1={PAD_TOP + PLOT_H / 2 - 5} x2={x + 2} y2={PAD_TOP + PLOT_H / 2 + 5} stroke="#ffffff" stroke-width="1.2" />
  </g>
{/snippet}

{#if chartGeometry}
  <div class="relative w-full select-none" bind:clientWidth={chartWidth}>
    <svg
      bind:this={svgEl}
      role="img"
      aria-label="Wykres profilu wysokościowego trasy"
      width={chartWidth}
      height={CHART_HEIGHT}
      class="block cursor-crosshair touch-none"
      onpointermove={handlePointerMove}
      onpointerup={handlePointerUp}
      onpointercancel={handlePointerUp}
      onpointerleave={handlePointerLeave}
    >
      <defs>
        <linearGradient id="ridge-elev-fill" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color={routeColor} stop-opacity="0.32" />
          <stop offset="100%" stop-color={routeColor} stop-opacity="0.02" />
        </linearGradient>
      </defs>

      {#each chartGeometry.yTicks as tick (tick.label + tick.y)}
        <line x1={PAD_LEFT} y1={tick.y} x2={PAD_LEFT + plotW} y2={tick.y} stroke="var(--color-line-subtle)" stroke-dasharray="2 3" />
        <text x={PAD_LEFT - 6} y={tick.y + 3} text-anchor="end" fill="var(--color-ink-muted)" font-size="10" font-family="var(--font-mono)">
          {tick.label}
        </text>
      {/each}

      {#each chartGeometry.xTicks as tick (tick.x)}
        <text x={tick.x} y={CHART_HEIGHT - 6} text-anchor={tick.align} fill="var(--color-ink-muted)" font-size="10" font-family="var(--font-mono)">
          {tick.label}
        </text>
      {/each}

      <path d={chartGeometry.areaPath} fill="url(#ridge-elev-fill)" />
      <path d={chartGeometry.linePath} fill="none" stroke={routeColor} stroke-width="2" stroke-linejoin="round" stroke-linecap="round" />

      {#if !trimHandles && plottedPois.length > 0}
        {#each plottedPois as item (item.poi.id)}
          {@const isHighlighted = activeHoveredPoi?.poi.id === item.poi.id}
          {@const color = poiColor(item.poi.kind)}
          <g
            role="button"
            tabindex="0"
            aria-label={`${poiKindLabel(item.poi.kind)}: ${item.poi.name}`}
            class="cursor-pointer"
            onpointerenter={() => {
              routeState.hoveredPoiId = item.poi.id;
              routeState.hoverDistanceM = item.profileDistM;
            }}
            onpointerleave={() => {
              if (routeState.hoveredPoiId === item.poi.id) {
                routeState.hoveredPoiId = null;
              }
            }}
            onclick={(e) => {
              e.stopPropagation();
              onFocusPoi(item.poi);
            }}
            onkeydown={(e) => {
              if (e.key === "Enter" || e.key === " ") {
                e.preventDefault();
                onFocusPoi(item.poi);
              }
            }}
          >
            {#if item.showLabel || isHighlighted}
              <line x1={item.x} y1={PAD_TOP - 4} x2={item.x} y2={item.y - 5} stroke={color} stroke-opacity={isHighlighted ? "0.9" : "0.45"} stroke-width="1" stroke-dasharray="2 2" />
            {/if}

            {#if item.poi.kind === "peak"}
              <polygon points={`${item.x},${item.y - 6} ${item.x - 4.5},${item.y + 3} ${item.x + 4.5},${item.y + 3}`} fill={color} stroke="var(--color-canvas)" stroke-width={isHighlighted ? "1.8" : "1.2"} />
            {:else if item.poi.kind === "hut"}
              <rect x={item.x - 4} y={item.y - 4} width="8" height="8" rx="1.5" fill={color} stroke="var(--color-canvas)" stroke-width={isHighlighted ? "1.8" : "1.2"} />
            {:else}
              <polygon points={`${item.x},${item.y - 5} ${item.x + 4.5},${item.y} ${item.x},${item.y + 5} ${item.x - 4.5},${item.y}`} fill={color} stroke="var(--color-canvas)" stroke-width={isHighlighted ? "1.8" : "1.2"} />
            {/if}

            {#if item.showLabel}
              <text x={item.x} y={PAD_TOP - 8} text-anchor="middle" fill={isHighlighted ? "var(--color-ink)" : "var(--color-ink-secondary)"} font-size="9.5" font-weight={isHighlighted ? "600" : "500"}>
                {item.shortLabel}
              </text>
            {/if}
          </g>
        {/each}
      {/if}

      {#if trimHandles}
        {#if trimHandles.startX > PAD_LEFT}
          <rect x={PAD_LEFT} y={PAD_TOP} width={Math.max(0, trimHandles.startX - PAD_LEFT)} height={PLOT_H} fill="var(--color-canvas)" fill-opacity="0.72" />
        {/if}
        {#if trimHandles.endX < PAD_LEFT + plotW}
          <rect x={trimHandles.endX} y={PAD_TOP} width={Math.max(0, PAD_LEFT + plotW - trimHandles.endX)} height={PLOT_H} fill="var(--color-canvas)" fill-opacity="0.72" />
        {/if}
        {@render trimHandle("start", trimHandles.startX, "var(--color-success)", "Początek przycięcia", trimRange?.[0] ?? 0, chartGeometry.totalDistM)}
        {@render trimHandle("end", trimHandles.endX, routeColor, "Koniec przycięcia", trimRange?.[1] ?? 0, chartGeometry.totalDistM)}
      {/if}

      {#if hoverCoords && !draggingHandle}
        <line x1={hoverCoords.x} y1={PAD_TOP} x2={hoverCoords.x} y2={PAD_TOP + PLOT_H} stroke="var(--color-ink-secondary)" stroke-width="1" stroke-dasharray="3 2" />
        <circle cx={hoverCoords.x} cy={hoverCoords.y} r="4.5" fill={routeColor} stroke="var(--color-ink)" stroke-width="1.5" />
      {/if}
    </svg>

    {#if hoverCoords && !draggingHandle}
      <ElevationHoverTooltip
        x={hoverCoords.x}
        placeLeft={hoverCoords.placeLeft}
        {chartWidth}
        hoverPoint={hoverCoords.hp}
        {activeHoveredPoi}
        poiLeg={activeHoveredPoi ? (legsById.get(activeHoveredPoi.poi.id) ?? null) : null}
      />
    {/if}
  </div>
{/if}
