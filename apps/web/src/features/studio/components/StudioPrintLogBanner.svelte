<script lang="ts">
  import { Check, Printer, X } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import type { PrintPromptData } from "../state/studioPrintPrompt.svelte";

  let {
    prompt,
    isLogging,
    onConfirm,
    onDismiss,
  }: {
    prompt: PrintPromptData;
    isLogging: boolean;
    onConfirm: () => void;
    onDismiss: () => void;
  } = $props();
</script>

<div
  class="pointer-events-auto absolute top-3 left-1/2 z-30 flex -translate-x-1/2 items-center gap-2.5 rounded-md border border-accent/50 bg-glass px-3 py-2 text-xs text-ink shadow-popover backdrop-blur-md"
>
  <Printer size={14} class="shrink-0 text-accent" />
  {#if prompt.saved}
    <span class="font-medium text-emerald-400">
      Zapisano w dzienniku wydruków!
    </span>
  {:else}
    <span class="max-w-[240px] truncate sm:max-w-none">
      Wyeksportowano model — dodać wpis do dziennika wydruków?
    </span>
    <Button
      size="sm"
      variant="primary"
      disabled={isLogging}
      onclick={onConfirm}
      class="h-7 px-2.5 text-[11px]"
    >
      <Check size={12} />
      <span>{isLogging ? "Zapis..." : "Zapisz jako wydruk"}</span>
    </Button>
  {/if}
  <button
    type="button"
    onclick={onDismiss}
    aria-label="Zamknij"
    class="flex h-6 w-6 cursor-pointer items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink"
  >
    <X size={13} />
  </button>
</div>
