<script lang="ts">
  import type { Snippet } from "svelte";
  import type { HTMLButtonAttributes } from "svelte/elements";
  import type { UiTone } from "./types";

  type Size = "xs" | "sm";
  type Rounded = "sm" | "full";

  let {
    tone = "neutral",
    size = "xs",
    rounded = "sm",
    active = false,
    ref = $bindable<HTMLButtonElement | undefined>(),
    class: className = "",
    type = "button",
    children,
    ...rest
  }: HTMLButtonAttributes & {
    tone?: UiTone;
    size?: Size;
    rounded?: Rounded;
    active?: boolean;
    ref?: HTMLButtonElement | undefined;
    class?: HTMLButtonAttributes["class"];
    children?: Snippet;
  } = $props();

  const toneClasses: Record<UiTone, string> = {
    neutral:
      "border-line-subtle bg-surface/65 text-ink-secondary hover:border-line hover:text-ink",
    accent: "border-accent/40 bg-accent-soft text-accent hover:brightness-110",
    success:
      "border-success/35 bg-success-soft text-success hover:brightness-110",
    warning:
      "border-warning/35 bg-warning-soft text-warning hover:brightness-110",
    info: "border-info/35 bg-info-soft text-info hover:brightness-110",
    danger: "border-danger/35 bg-danger-soft text-danger hover:brightness-110",
  };

  const sizeClasses: Record<Size, string> = {
    xs: "h-5 px-1.5 text-[10px] gap-1",
    sm: "h-6 px-2 text-[11px] gap-1",
  };

  const roundedClasses: Record<Rounded, string> = {
    sm: "rounded-sm",
    full: "rounded-full",
  };

  const resolvedTone = $derived<UiTone>(
    active && tone === "neutral" ? "accent" : tone,
  );
</script>

<button
  bind:this={ref}
  {type}
  class={[
    "inline-flex shrink-0 items-center leading-none font-medium border transition-colors duration-120 select-none cursor-pointer",
    "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
    "disabled:opacity-40 disabled:pointer-events-none",
    toneClasses[resolvedTone],
    active && tone !== "neutral" && "ring-1 ring-ink/40",
    sizeClasses[size],
    roundedClasses[rounded],
    className,
  ]}
  {...rest}
>
  {@render children?.()}
</button>
