<script lang="ts">
  import type { ColorSwatchOption } from "./types";

  let {
    value = $bindable(),
    options,
    allowCustom = false,
  }: {
    value: string;
    options: readonly ColorSwatchOption[];
    allowCustom?: boolean;
  } = $props();
</script>

<div class="flex flex-wrap items-center gap-2">
  {#each options as opt (opt.value)}
    {@const isActive = value.toLowerCase() === opt.value.toLowerCase()}
    <button
      type="button"
      title={opt.label}
      aria-label={opt.label}
      aria-pressed={isActive}
      onclick={() => (value = opt.value)}
      style:background-color={opt.value}
      class={[
        "h-6 w-6 rounded-full border border-white/20 cursor-pointer transition-transform duration-120 hover:scale-110",
        isActive &&
          "ring-2 ring-ink ring-offset-2 ring-offset-surface scale-105",
      ]}
    ></button>
  {/each}

  {#if allowCustom}
    <label
      title="Własny kolor"
      class="relative flex h-6 w-6 items-center justify-center rounded-full border border-dashed border-line-strong text-xs text-ink-muted hover:text-ink hover:border-ink cursor-pointer overflow-hidden"
    >
      <span>+</span>
      <input
        type="color"
        bind:value
        aria-label="Własny kolor"
        class="absolute inset-0 opacity-0 cursor-pointer"
      />
    </label>
  {/if}
</div>
