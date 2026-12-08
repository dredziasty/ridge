<script lang="ts">
  let {
    variant = "mark",
    size = 24,
    decorative = true,
    label = "Ridge",
    class: extraClass = "",
  }: {
    variant?: "mark" | "tile";
    size?: number;
    decorative?: boolean;
    label?: string;
    class?: string;
  } = $props();

  let markWidth = $derived(Math.round((size * 560) / 600));
</script>

{#if variant === "tile"}
  <svg
    xmlns="http://www.w3.org/2000/svg"
    viewBox="0 0 512 512"
    width={size}
    height={size}
    class={["shrink-0", extraClass]}
    aria-hidden={decorative ? "true" : undefined}
    role={decorative ? undefined : "img"}
    aria-label={decorative ? undefined : label}
  >
    <rect
      x="5"
      y="5"
      width="502"
      height="502"
      rx="107"
      fill="var(--color-canvas, #0d1014)"
      stroke="var(--color-hover, #262e3d)"
      stroke-width="10"
    />
    <g transform="translate(-56.67 -55.47) scale(0.62293)">
      <path d="M230 752 L380 602 V800 H230 Z" fill="var(--color-ink, #f3f5f8)" />
      <path
        d="M230 200 H530 C601.5 200 663.9 224.5 702 268 L577 384 L499 306 L407 405 L379 387 L230 535 Z"
        fill="var(--color-ink, #f3f5f8)"
      />
      <path
        d="M723 297 C765.5 370.4 770.6 532 619 589 L787 800 H622 L476 614 L516 548 L578 523 L654 404 L552 493 L482 511 L230 770 V646 L430 482 L536 464 Z"
        fill="var(--color-accent, #f97316)"
      />
    </g>
  </svg>
{:else}
  <svg
    xmlns="http://www.w3.org/2000/svg"
    viewBox="0 0 560 600"
    width={markWidth}
    height={size}
    class={["shrink-0", extraClass]}
    aria-hidden={decorative ? "true" : undefined}
    role={decorative ? undefined : "img"}
    aria-label={decorative ? undefined : label}
  >
    <g transform="translate(-228.5 -200)">
      <path d="M230 752 L380 602 V800 H230 Z" fill="var(--color-ink, #f3f5f8)" />
      <path
        d="M230 200 H530 C601.5 200 663.9 224.5 702 268 L577 384 L499 306 L407 405 L379 387 L230 535 Z"
        fill="var(--color-ink, #f3f5f8)"
      />
      <path
        d="M723 297 C765.5 370.4 770.6 532 619 589 L787 800 H622 L476 614 L516 548 L578 523 L654 404 L552 493 L482 511 L230 770 V646 L430 482 L536 464 Z"
        fill="var(--color-accent, #f97316)"
      />
    </g>
  </svg>
{/if}
