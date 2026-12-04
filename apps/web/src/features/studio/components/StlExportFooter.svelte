<script lang="ts">
  import { Download, Package } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import type { PrintMode } from "../model/studioTypes";

  let {
    mode,
    canDownload,
    isExporting,
    errorMessage,
    onDownloadBundle,
    onDownloadBaseStl,
    onDownloadBase3mf,
    onDownloadInsertStl,
  }: {
    mode: PrintMode;
    canDownload: boolean;
    isExporting: boolean;
    errorMessage: string | null;
    onDownloadBundle: () => void;
    onDownloadBaseStl: () => void;
    onDownloadBase3mf: () => void;
    onDownloadInsertStl: () => void;
  } = $props();
</script>

<footer
  class="flex flex-col gap-2 border-t border-line-subtle bg-canvas/40 px-4 py-3"
>
  {#if errorMessage}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-2.5 py-1.5 text-xs text-danger"
    >
      {errorMessage}
    </p>
  {/if}

  <Button
    variant="primary"
    fullWidth
    onclick={onDownloadBundle}
    disabled={!canDownload || isExporting}
  >
    <Package size={15} />
    <span>{isExporting ? "Generowanie..." : "Pobierz komplet (ZIP)"}</span>
  </Button>

  <div class="grid grid-cols-2 gap-2">
    {#if mode === "inlay"}
      <Button
        size="sm"
        variant="secondary"
        onclick={onDownloadBaseStl}
        disabled={!canDownload || isExporting}
      >
        <Download size={13} />
        <span>Mapa (STL)</span>
      </Button>
    {:else}
      <Button
        size="sm"
        variant="secondary"
        onclick={onDownloadBase3mf}
        disabled={!canDownload || isExporting}
      >
        <Download size={13} />
        <span>Mapa (3MF)</span>
      </Button>
    {/if}

    <Button
      size="sm"
      variant="secondary"
      onclick={onDownloadInsertStl}
      disabled={!canDownload || isExporting}
    >
      <Download size={13} />
      <span>Trasa (STL)</span>
    </Button>
  </div>
</footer>
