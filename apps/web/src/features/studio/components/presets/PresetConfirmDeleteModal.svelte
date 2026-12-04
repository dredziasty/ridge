<script lang="ts">
  import { Button, Modal } from "@/shared/ui";
  import type { StudioPreset } from "../../model/presetConfig";

  let {
    open = $bindable(false),
    preset,
    isSaving = false,
    onDeletePreset,
  }: {
    open: boolean;
    preset: StudioPreset | null;
    isSaving?: boolean;
    onDeletePreset: (id: string) => Promise<void>;
  } = $props();

  let error = $state<string | null>(null);

  $effect(() => {
    if (open) error = null;
  });

  async function handleConfirm() {
    if (!preset) return;
    error = null;
    try {
      await onDeletePreset(preset.id);
      open = false;
    } catch (err) {
      error =
        err instanceof Error ? err.message : "Nie udało się usunąć presetu.";
    }
  }
</script>

<Modal bind:open title="Usunąć preset?">
  <div class="flex flex-col gap-2.5">
    <p class="m-0">
      Czy na pewno chcesz usunąć preset
      <strong class="text-ink">„{preset?.name ?? ""}”</strong>?
      Zapisane konfiguracje istniejących tras pozostaną bez zmian.
    </p>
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
      variant="danger"
      onclick={handleConfirm}
      disabled={isSaving}
    >
      {isSaving ? "Usuwanie..." : "Usuń preset"}
    </Button>
  {/snippet}
</Modal>
