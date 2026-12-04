<script lang="ts">
  import { Button, Modal } from "@/shared/ui";
  import type { PresetConfig, StudioPreset } from "../../model/presetConfig";
  import { summarizePresetConfig } from "./presetSummary";

  let {
    open = $bindable(false),
    preset,
    currentConfig,
    isSaving = false,
    onOverwritePreset,
    onSaved,
  }: {
    open: boolean;
    preset: StudioPreset | null;
    currentConfig: PresetConfig;
    isSaving?: boolean;
    onOverwritePreset: (id: string) => Promise<void>;
    onSaved: () => void;
  } = $props();

  let error = $state<string | null>(null);

  $effect(() => {
    if (open) error = null;
  });

  async function handleConfirm() {
    if (!preset) return;
    error = null;
    try {
      await onOverwritePreset(preset.id);
      open = false;
      onSaved();
    } catch (err) {
      error =
        err instanceof Error ? err.message : "Nie udało się nadpisać presetu.";
    }
  }
</script>

<Modal bind:open title="Nadpisać preset?">
  <div class="flex flex-col gap-2.5">
    <p class="m-0">
      Czy na pewno chcesz zastąpić zapisane parametry presetu
      <strong class="text-ink">„{preset?.name ?? ""}”</strong>
      bieżącymi ustawieniami ze Studia?
    </p>
    <div
      class="rounded-sm border border-line-subtle bg-elevated/45 px-2.5 py-1.5 font-mono text-[11px] text-ink-secondary"
    >
      Nowe ustawienia: {summarizePresetConfig(currentConfig)}
    </div>
    {#if error}
      <p
        class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-2.5 py-1.5 text-xs text-danger"
      >
        {error}
      </p>
    {/if}
  </div>

  {#snippet footer()}
    <Button
      size="sm"
      variant="ghost"
      onclick={() => (open = false)}
      disabled={isSaving}
    >
      Anuluj
    </Button>
    <Button
      size="sm"
      variant="primary"
      onclick={handleConfirm}
      disabled={isSaving}
    >
      {isSaving ? "Nadpisywanie..." : "Nadpisz"}
    </Button>
  {/snippet}
</Modal>
