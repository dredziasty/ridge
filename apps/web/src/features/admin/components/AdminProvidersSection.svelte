<script lang="ts">
  import { Map, Pencil, Plus, Trash2 } from "@lucide/svelte";
  import type { BasemapProvider } from "@/shared/geo/mapTypes";
  import { Badge, Button, Switch } from "@/shared/ui";
  import { mapState } from "@/features/map/state/map.svelte";
  import { adminState } from "../state/admin.svelte";
  import ProviderFormModal from "./ProviderFormModal.svelte";

  let error = $state("");
  let modalOpen = $state(false);
  let editingProvider = $state<BasemapProvider | null>(null);

  function openAddProvider() {
    editingProvider = null;
    modalOpen = true;
  }

  function openEditProvider(item: BasemapProvider) {
    editingProvider = item;
    modalOpen = true;
  }

  async function handleToggleProvider(providerId: string, next: boolean) {
    error = "";
    try {
      await adminState.toggleProvider(providerId, next);
    } catch (err) {
      error =
        err instanceof Error
          ? err.message
          : "Nie udało się przełączyć mapy bazowej";
    }
  }

  async function handleRemoveProvider(providerId: string) {
    error = "";
    try {
      await adminState.removeProvider(providerId);
    } catch (err) {
      error =
        err instanceof Error
          ? err.message
          : "Nie udało się usunąć mapy bazowej";
    }
  }
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex items-center justify-between gap-2">
    <div class="flex items-center gap-2">
      <Map size={17} class="text-accent" />
      <h2 class="m-0 text-base font-semibold text-ink">Mapy bazowe</h2>
      <Badge>{mapState.mapConfig?.basemaps.length ?? 0}</Badge>
    </div>
    <Button size="sm" variant="primary" onclick={openAddProvider}>
      <Plus size={14} />
      <span>Dodaj mapę</span>
    </Button>
  </div>

  {#if error}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
    >
      {error}
    </p>
  {/if}

  <ul class="m-0 flex list-none flex-col gap-2 p-0">
    {#each mapState.mapConfig?.basemaps ?? [] as item (item.id)}
      <li
        class={[
          "flex items-center justify-between gap-3 rounded-md border border-line-subtle bg-elevated/45 px-3.5 py-2.5 transition-opacity",
          !item.enabled && "opacity-50",
        ]}
      >
        <div class="min-w-0 flex-1">
          <div class="flex flex-wrap items-center gap-2">
            <strong class="text-[13px] font-medium text-ink">
              {item.name}
            </strong>
            <Badge>{item.group}</Badge>
            <Badge tone="neutral">{item.kind}</Badge>
            <Badge tone="neutral">z{item.max_zoom}</Badge>
            <Badge tone="neutral">{item.tile_size}px</Badge>
          </div>
          <code class="mt-1 block truncate font-mono text-[11px] text-ink-muted">
            {item.url}
          </code>
        </div>

        <div class="flex shrink-0 items-center gap-1.5">
          <Switch
            checked={item.enabled}
            onchange={(next) => void handleToggleProvider(item.id, next)}
          />
          <button
            type="button"
            title="Edytuj mapę"
            aria-label={`Edytuj mapę ${item.name}`}
            onclick={() => openEditProvider(item)}
            class="flex h-7 w-7 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
          >
            <Pencil size={14} />
          </button>
          <button
            type="button"
            title="Usuń mapę"
            aria-label={`Usuń mapę ${item.name}`}
            onclick={() => void handleRemoveProvider(item.id)}
            class="flex h-7 w-7 items-center justify-center rounded-sm text-ink-muted hover:bg-danger-soft hover:text-danger cursor-pointer"
          >
            <Trash2 size={14} />
          </button>
        </div>
      </li>
    {/each}
  </ul>
</section>

<ProviderFormModal bind:open={modalOpen} {editingProvider} />
