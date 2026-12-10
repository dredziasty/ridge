<script lang="ts">
  import { Route } from "@lucide/svelte";

  let {
    path = null,
    active = false,
    routeColor = "var(--color-accent)",
  }: {
    path?: string | null;
    active?: boolean;
    routeColor?: string;
  } = $props();

  type Point = { x: number; y: number };

  const endpoints = $derived.by<{
    start: Point;
    end: Point;
    isLoop: boolean;
  } | null>(() => {
    if (!path) return null;
    const matches = path.match(/[ML]\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)/g);
    if (!matches || matches.length < 2) return null;

    const parsePt = (token: string): Point | null => {
      const m = token.match(/[ML]\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)/);
      if (!m) return null;
      const x = Number(m[1]);
      const y = Number(m[2]);
      return Number.isFinite(x) && Number.isFinite(y) ? { x, y } : null;
    };

    const start = parsePt(matches[0]);
    const end = parsePt(matches[matches.length - 1]);
    if (!start || !end) return null;

    const dist = Math.hypot(end.x - start.x, end.y - start.y);
    return { start, end, isLoop: dist <= 2.5 };
  });
</script>

<div
  class={[
    "flex h-10 w-10 shrink-0 items-center justify-center overflow-hidden rounded-sm border transition-colors",
    active
      ? "border-accent/55 bg-canvas/85"
      : "border-line-subtle bg-surface/80 text-ink-secondary group-hover:border-line group-hover:text-ink",
  ]}
  aria-hidden="true"
>
  {#if path}
    <svg viewBox="0 0 44 44" class="h-full w-full">
      <path
        d={path}
        fill="none"
        stroke={active ? routeColor : "currentColor"}
        stroke-width="2.6"
        stroke-linecap="round"
        stroke-linejoin="round"
      />
      {#if endpoints}
        <circle
          cx={endpoints.start.x}
          cy={endpoints.start.y}
          r={endpoints.isLoop ? 2.6 : 2.1}
          fill="var(--color-success)"
        />
        {#if !endpoints.isLoop}
          <circle
            cx={endpoints.end.x}
            cy={endpoints.end.y}
            r="2.1"
            fill={routeColor}
          />
        {/if}
      {/if}
    </svg>
  {:else}
    <Route size={15} class="text-ink-muted" />
  {/if}
</div>
