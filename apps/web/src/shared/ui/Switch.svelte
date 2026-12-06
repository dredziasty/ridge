<script lang="ts">
  let {
    checked = $bindable(false),
    label,
    description,
    ariaLabel,
    disabled = false,
    onchange,
  }: {
    checked?: boolean;
    label?: string;
    description?: string;
    ariaLabel?: string;
    disabled?: boolean;
    onchange?: (next: boolean) => void;
  } = $props();

  function toggle() {
    if (disabled) return;
    const next = !checked;
    checked = next;
    onchange?.(next);
  }
</script>

<div class="flex items-center justify-between gap-3">
  {#if label || description}
    <div class="flex flex-col min-w-0">
      {#if label}
        <span class="text-[13px] text-ink leading-tight">{label}</span>
      {/if}
      {#if description}
        <span class="text-[11px] text-ink-muted leading-snug mt-0.5">
          {description}
        </span>
      {/if}
    </div>
  {/if}

  <button
    type="button"
    role="switch"
    aria-checked={checked}
    aria-label={ariaLabel ?? label ?? "Przełącz"}
    {disabled}
    onclick={toggle}
    class={[
      "relative inline-flex h-5 w-9 shrink-0 items-center rounded-full border transition-colors duration-150 cursor-pointer",
      "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
      "disabled:opacity-40 disabled:pointer-events-none",
      checked ? "bg-accent border-accent" : "bg-elevated border-line-strong",
    ]}
  >
    <span
      class={[
        "pointer-events-none block h-3.5 w-3.5 rounded-full bg-white shadow-xs transition-transform duration-150",
        checked ? "translate-x-[18px]" : "translate-x-0.5",
      ]}
    ></span>
  </button>
</div>
