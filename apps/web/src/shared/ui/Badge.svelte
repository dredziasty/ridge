<script lang="ts">
  import type { Snippet } from "svelte";

  type Tone = "neutral" | "accent" | "success" | "warning" | "info" | "danger";

  let {
    tone = "neutral",
    children,
  }: {
    tone?: Tone;
    children?: Snippet;
  } = $props();

  const toneClasses: Record<Tone, string> = {
    neutral: "bg-elevated text-ink-secondary border-line-subtle",
    accent: "bg-accent-soft text-accent border-accent/30",
    success: "bg-success-soft text-success border-success/30",
    warning: "bg-warning-soft text-warning border-warning/30",
    info: "bg-info-soft text-info border-info/30",
    danger: "bg-danger-soft text-danger border-danger/30",
  };
</script>

<span
  class={[
    "inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[11px] font-medium leading-none",
    toneClasses[tone],
  ]}
>
  {@render children?.()}
</span>
