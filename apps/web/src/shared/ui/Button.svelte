<script lang="ts">
  import type { Snippet } from "svelte";
  import type { HTMLButtonAttributes } from "svelte/elements";

  type Variant = "primary" | "secondary" | "ghost" | "danger";
  type Size = "sm" | "md" | "icon";

  let {
    variant = "secondary",
    size = "md",
    active = false,
    fullWidth = false,
    class: className = "",
    type = "button",
    children,
    ...rest
  }: HTMLButtonAttributes & {
    variant?: Variant;
    size?: Size;
    active?: boolean;
    fullWidth?: boolean;
    class?: string;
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
  };

  const sizeClasses: Record<Size, string> = {
    sm: "h-7 px-2.5 text-xs gap-1.5",
    md: "h-9 px-3.5 text-[13px] gap-2",
    icon: "h-9 w-9 p-0 justify-center",
  };
</script>

<button
  {type}
  class={[
    "inline-flex items-center justify-center rounded-sm border font-medium transition-colors duration-120 select-none cursor-pointer",
    "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
    "disabled:opacity-40 disabled:pointer-events-none",
    variantClasses[variant],
    sizeClasses[size],
    active &&
      variant !== "primary" &&
      "bg-accent-soft text-accent border-accent/40",
    fullWidth && "w-full",
    className,
  ]}
  {...rest}
>
  {@render children?.()}
</button>
