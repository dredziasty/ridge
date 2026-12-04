<script lang="ts">
  import { Database, RefreshCw, Trash2 } from "@lucide/svelte";
  import { Button, Modal, StatTile } from "@/shared/ui";
  import { formatBytes } from "../lib/formatters";
  import { adminState } from "../state/admin.svelte";

  let busy = $state(false);
  let error = $state("");
  let confirmClearOpen = $state(false);

  async function handleConfirmClearCache() {
    busy = true;
    error = "";
    try {
      await adminState.clearTileCache();
      confirmClearOpen = false;
    } catch (err) {
      error =
        err instanceof Error ? err.message : "Nie udało się wyczyścić cache";
    } finally {
      busy = false;
    }
  }
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex items-center gap-2">
    <Database size={17} class="text-accent" />
    <h2 class="m-0 text-base font-semibold text-ink">
      Globalny cache kafelków
    </h2>
  </div>

  <p class="m-0 text-xs leading-relaxed text-ink-muted">
    Współdzielony cache RAM + dysk (<code class="font-mono text-ink-secondary">
      data/tile_cache.redb
    </code>).
  </p>

  {#if error}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
    >
      {error}
    </p>
  {/if}

  {#if adminState.cacheStats}
    <div class="grid grid-cols-2 gap-2.5">
      <StatTile
        label="Kafelki (dysk)"
        value={adminState.cacheStats.disk_entries.toLocaleString("pl-PL")}
      />
      <StatTile
        label="Rozmiar (dysk)"
        value={formatBytes(adminState.cacheStats.disk_bytes)}
      />
      <StatTile
        label="Kafelki (RAM)"
        value={adminState.cacheStats.ram_entries.toLocaleString("pl-PL")}
      />
      <StatTile
        label="Rozmiar (RAM)"
        value={formatBytes(adminState.cacheStats.ram_bytes)}
      />
    </div>
  {:else}
    <p class="m-0 text-xs text-ink-muted">Ładowanie statystyk...</p>
  {/if}

  <div class="grid grid-cols-2 gap-2 pt-1">
    <Button
      variant="secondary"
      onclick={() => void adminState.loadCacheStats()}
      disabled={busy}
    >
      <RefreshCw size={14} />
      <span>Odśwież</span>
    </Button>
    <Button
      variant="danger"
      onclick={() => (confirmClearOpen = true)}
      disabled={busy ||
        (!adminState.cacheStats?.disk_entries &&
          !adminState.cacheStats?.ram_entries)}
    >
      <Trash2 size={14} />
      <span>Wyczyść</span>
    </Button>
  </div>
</section>

<Modal
  bind:open={confirmClearOpen}
  title="Wyczyścić globalny cache?"
  dismissible={!busy}
>
  <p class="m-0">
    Wszystkie zapisane kafelki mapy i DEM w
    <code class="font-mono text-ink">data/tile_cache.redb</code> oraz lokalnym
    cache przeglądarki zostaną usunięte i pobrane ponownie przy kolejnym użyciu.
  </p>

  {#snippet footer()}
    <Button
      variant="secondary"
      onclick={() => (confirmClearOpen = false)}
      disabled={busy}
    >
      Anuluj
    </Button>
    <Button variant="danger" onclick={handleConfirmClearCache} disabled={busy}>
      {busy ? "Czyszczenie..." : "Wyczyść cache"}
    </Button>
  {/snippet}
</Modal>
