<script lang="ts">
  import { Clock, LoaderCircle, MapPin } from "@lucide/svelte";
  import { Button, InputField } from "@/shared/ui";
  import { photoState } from "../state/photos.svelte";

  let showOffsetControls = $state(false);
  let offsetMinutes = $state(0);
  let overwriteGpx = $state(false);

  async function runGpxMatch() {
    await photoState.matchUnpinnedToGpx(
      Math.round(offsetMinutes * 60),
      overwriteGpx,
    );
  }
</script>

<div
  class="flex flex-col gap-2 rounded-md border border-line-subtle bg-elevated/45 px-3 py-2.5"
>
  <div class="flex items-center justify-between gap-2">
    <span class="inline-flex items-center gap-1.5 text-[11px] font-medium text-ink">
      <Clock size={12} class="text-accent" />
      <span>Dopasowanie do śladu GPX</span>
    </span>
    <button
      type="button"
      onclick={() => (showOffsetControls = !showOffsetControls)}
      class="text-[10px] text-ink-muted hover:text-ink cursor-pointer"
    >
      {showOffsetControls ? "Ukryj korektę" : "Korekta czasu"}
    </button>
  </div>

  {#if showOffsetControls}
    <div class="flex flex-col gap-1.5">
      <InputField
        label="Przesunięcie zegara (min)"
        layout="inline"
        size="sm"
        type="number"
        bind:value={offsetMinutes}
        min={-720}
        max={720}
        step={1}
        mono
        align="right"
        fieldClass="w-20"
      />
      <label class="flex items-center gap-1.5 text-[11px] text-ink-secondary cursor-pointer">
        <input type="checkbox" bind:checked={overwriteGpx} />
        <span>Przelicz też wcześniej dopasowane z GPX</span>
      </label>
    </div>
  {/if}

  <Button
    size="sm"
    variant="secondary"
    fullWidth
    disabled={photoState.isMatchingGpx ||
      (!overwriteGpx && photoState.unpinnedWithTimestampCount === 0)}
    onclick={() => void runGpxMatch()}
  >
    {#if photoState.isMatchingGpx}
      <LoaderCircle size={13} class="animate-spin" />
      <span>Dopasowywanie…</span>
    {:else}
      <MapPin size={13} />
      <span>
        Dopasuj po czasie GPX
        {#if !overwriteGpx && photoState.unpinnedWithTimestampCount > 0}
          ({photoState.unpinnedWithTimestampCount})
        {/if}
      </span>
    {/if}
  </Button>

  {#if photoState.matchFeedback}
    <p class="m-0 text-[11px] text-ink-secondary">
      {photoState.matchFeedback}
    </p>
  {/if}
</div>
