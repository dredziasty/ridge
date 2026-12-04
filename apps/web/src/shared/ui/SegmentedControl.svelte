<script lang="ts" generics="T extends string">
  import type { SegmentedOption } from "./types";

  let {
    value = $bindable(),
    options,
    size = "md",
    fullWidth = true,
    class: className = "",
  }: {
    value: T;
    options: readonly SegmentedOption<T>[];
    size?: "sm" | "md";
    fullWidth?: boolean;
    class?: string;
  } = $props();
</script>

<div
  role="tablist"
  class={[
    "inline-flex items-center gap-0.5 rounded-sm bg-canvas/80 p-0.5 border border-line-subtle",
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
      onclick={() => (value = opt.value)}
      class={[
        "rounded-[5px] font-medium transition-colors duration-120 cursor-pointer select-none whitespace-nowrap",
        fullWidth && "flex-1",
        size === "sm" ? "h-7 px-2.5 text-xs" : "h-8 px-3 text-[13px]",
        isSelected
          ? "bg-elevated text-ink shadow-xs border border-line"
          : "text-ink-muted hover:text-ink border border-transparent",
      ]}
    >
      {opt.label}
    </button>
  {/each}
</div>
