<script lang="ts">
  let {
    label,
    value,
    sublabel,
  }: {
    label: string;
    value: string;
    sublabel?: string;
  } = $props();
</script>

<div
  class="flex flex-col gap-0.5 rounded-sm border border-line-subtle bg-elevated/60 px-3 py-2"
>
  <span class="text-[11px] font-medium uppercase tracking-wider text-ink-muted">
    {label}
  </span>
  <strong class="font-mono text-sm font-semibold text-ink tabular-nums">
    {value}
  </strong>
  {#if sublabel}
    <span class="text-[11px] text-ink-muted">{sublabel}</span>
  {/if}
</div>
