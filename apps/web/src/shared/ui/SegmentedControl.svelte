<script lang="ts" generics="T extends string">
  import type { SegmentedOption } from "./types";

  type Size = "xs" | "sm" | "md";
  type Variant = "default" | "glass";

  let {
    value = $bindable(),
    options,
    size = "md",
    variant = "default",
    fullWidth = true,
    onchange,
    class: className = "",
  }: {
    value: T;
    options: readonly SegmentedOption<T>[];
    size?: Size;
    variant?: Variant;
    fullWidth?: boolean;
    onchange?: (value: T) => void;
    class?: string;
  } = $props();

  const sizeClasses: Record<Size, string> = {
    xs: "h-5 px-2 text-[10px]",
    sm: "h-7 px-2.5 text-xs",
    md: "h-8 px-3 text-[13px]",
  };

  const glassContainerClasses: Record<Size, string> = {
    xs: "h-7 p-0.5",
    sm: "h-9 p-0.5",
    md: "h-10 p-1",
  };

  const glassButtonClasses: Record<Size, string> = {
    xs: "h-full rounded-[5px] px-2 text-[11px] font-semibold",
    sm: "h-full rounded-[5px] px-2.5 text-xs font-semibold",
    md: "h-full rounded-[6px] px-2.5 text-xs font-semibold",
  };

  function handleSelect(next: T) {
    value = next;
    onchange?.(next);
  }
</script>

<div
  role="tablist"
  class={[
    "inline-flex items-center gap-0.5",
    variant === "glass"
      ? [
          "rounded-md border border-line bg-glass shadow-panel backdrop-blur-md",
          glassContainerClasses[size],
        ]
      : "rounded-sm border border-line-subtle bg-canvas/80 p-0.5",
    fullWidth && "flex w-full",
    className,
  ]}
>
  {#each options as opt (opt.value)}
    {@const isSelected = value === opt.value}
    <button
      type="button"
      role="tab"
      aria-selected={isSelected}
      title={opt.title}
      onclick={() => handleSelect(opt.value)}
      class={[
        "font-medium transition-colors duration-120 cursor-pointer select-none whitespace-nowrap",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
        fullWidth && "flex-1",
        variant === "glass"
          ? glassButtonClasses[size]
          : ["rounded-[5px]", sizeClasses[size]],
        isSelected
          ? variant === "glass"
            ? "bg-accent text-white shadow-xs border border-transparent"
            : "bg-elevated text-ink shadow-xs border border-line"
          : "text-ink-muted hover:text-ink border border-transparent",
      ]}
    >
      {opt.label}
    </button>
  {/each}
</div>
