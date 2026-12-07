<script lang="ts">
  import type { Snippet } from "svelte";
  import type { HTMLButtonAttributes } from "svelte/elements";

  type Variant =
    | "primary"
    | "secondary"
    | "ghost"
    | "danger"
    | "danger-ghost"
    | "glass";
  type Size =
    | "xs"
    | "sm"
    | "md"
    | "lg"
    | "icon-xs"
    | "icon-sm"
    | "icon"
    | "icon-lg";
  type Rounded = "none" | "sm" | "md" | "full";

  let {
    variant = "secondary",
    size = "md",
    rounded,
    active = false,
    fullWidth = false,
    href,
    download,
    target,
    rel,
    ref = $bindable<HTMLButtonElement | undefined>(),
    class: className = "",
    type = "button",
    children,
    ...rest
  }: HTMLButtonAttributes & {
    variant?: Variant;
    size?: Size;
    rounded?: Rounded;
    active?: boolean;
    fullWidth?: boolean;
    href?: string;
    download?: string;
    target?: string;
    rel?: string;
    ref?: HTMLButtonElement | undefined;
    class?: HTMLButtonAttributes["class"];
    children?: Snippet;
  } = $props();

  const variantClasses: Record<Variant, string> = {
    primary:
      "bg-accent text-white border-accent hover:bg-accent-hover hover:border-accent-hover shadow-xs",
    secondary:
      "bg-elevated text-ink border-line hover:bg-hover hover:border-line-strong",
    ghost:
      "bg-transparent text-ink-secondary border-transparent hover:bg-elevated hover:text-ink",
    danger:
      "bg-danger text-white border-danger hover:bg-danger-hover hover:border-danger-hover",
    "danger-ghost":
      "bg-transparent text-ink-muted border-transparent hover:bg-danger-soft hover:text-danger",
    glass:
      "bg-glass text-ink border-line shadow-panel backdrop-blur-md hover:bg-elevated",
  };

  const activeVariantClasses: Record<Variant, string> = {
    primary:
      "bg-accent text-white border-accent hover:bg-accent-hover hover:border-accent-hover shadow-xs",
    secondary:
      "bg-accent-soft text-accent border-accent/40 hover:bg-accent-soft",
    ghost: "bg-accent-soft text-accent border-accent/40 hover:bg-accent-soft",
    danger: "bg-accent-soft text-accent border-accent/40 hover:bg-accent-soft",
    "danger-ghost":
      "bg-accent-soft text-accent border-accent/40 hover:bg-accent-soft",
    glass:
      "bg-accent-soft text-accent border-accent/50 shadow-panel backdrop-blur-md hover:bg-accent-soft",
  };

  const sizeClasses: Record<Size, string> = {
    xs: "h-6 px-2 text-[11px] gap-1",
    sm: "h-7 px-2.5 text-xs gap-1.5",
    md: "h-9 px-3.5 text-[13px] gap-2",
    lg: "h-10 px-4 text-sm gap-2",
    "icon-xs": "h-6 w-6 p-0 shrink-0 justify-center",
    "icon-sm": "h-7 w-7 p-0 shrink-0 justify-center",
    icon: "h-9 w-9 p-0 shrink-0 justify-center",
    "icon-lg": "h-10 w-10 p-0 shrink-0 justify-center",
  };

  const glassSizeOverrides: Partial<Record<Size, string>> = {
    md: "h-9 px-3 text-xs gap-2",
    lg: "h-10 px-3 text-xs gap-2",
  };

  const roundedClasses: Record<Rounded, string> = {
    none: "rounded-none",
    sm: "rounded-sm",
    md: "rounded-md",
    full: "rounded-full",
  };

  const resolvedSizeClass = $derived(
    variant === "glass"
      ? (glassSizeOverrides[size] ?? sizeClasses[size])
      : sizeClasses[size],
  );

  const resolvedRounded = $derived<Rounded>(
    rounded ?? (variant === "glass" ? "md" : "sm"),
  );

  const buttonClass = $derived<HTMLButtonAttributes["class"]>([
    "inline-flex items-center justify-center border font-medium no-underline transition-colors duration-120 select-none cursor-pointer",
    "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
    "disabled:opacity-40 disabled:pointer-events-none",
    active ? activeVariantClasses[variant] : variantClasses[variant],
    resolvedSizeClass,
    roundedClasses[resolvedRounded],
    fullWidth && "w-full",
    className,
  ]);
</script>

{#if href}
  <a
    {href}
    {download}
    {target}
    {rel}
    title={rest.title}
    aria-label={rest["aria-label"]}
    class={buttonClass}
  >
    {@render children?.()}
  </a>
{:else}
  <button bind:this={ref} {type} class={buttonClass} {...rest}>
    {@render children?.()}
  </button>
{/if}
