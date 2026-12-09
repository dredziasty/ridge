<script lang="ts">
  import { Check, Copy } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import QrCodeSvg from "./QrCodeSvg.svelte";

  interface Props {
    appPageUrl: string;
    serverOrigin: string;
    copiedUrl: boolean;
    onCopyServerUrl: () => void;
  }

  let { appPageUrl, serverOrigin, copiedUrl, onCopyServerUrl }: Props = $props();
</script>

<div class="flex flex-col gap-5 lg:col-span-5">
  <section
    class="flex flex-col items-center gap-3.5 rounded-lg border border-line bg-surface p-5 text-center"
  >
    <div class="flex flex-col gap-1">
      <h3 class="m-0 text-sm font-semibold text-ink">Otwórz na telefonie</h3>
      <p class="m-0 text-xs leading-relaxed text-ink-muted">
        Zeskanuj kod QR aparatem w telefonie, zaloguj się przez SSO i pobierz APK
        bezpośrednio na urządzenie.
      </p>
    </div>

    {#if appPageUrl}
      <QrCodeSvg value={appPageUrl} size={172} label="Kod QR do pobrania Ridge" />
    {/if}

    {#if serverOrigin}
      <div
        class="flex w-full items-center justify-between gap-2 rounded-md border border-line-subtle bg-elevated/60 px-3 py-2 text-left"
      >
        <div class="flex min-w-0 flex-col">
          <span
            class="text-[10px] font-semibold uppercase tracking-wider text-ink-muted"
          >
            Adres serwera
          </span>
          <code class="truncate font-mono text-xs text-ink">{serverOrigin}</code>
        </div>
        <Button size="sm" variant="ghost" onclick={onCopyServerUrl}>
          {#if copiedUrl}
            <Check size={13} class="text-success" />
          {:else}
            <Copy size={13} />
          {/if}
        </Button>
      </div>
    {/if}
  </section>

  <section class="flex flex-col gap-3 rounded-lg border border-line bg-surface p-5">
    <h3 class="m-0 text-sm font-semibold text-ink">
      Jak zainstalować poza Google Play
    </h3>
    <ol
      class="m-0 flex flex-col gap-2.5 pl-4 text-xs leading-relaxed text-ink-secondary"
    >
      <li>
        Pobierz plik <code class="font-mono text-ink">.apk</code> bezpośrednio na
        telefon z Androidem (Android 7.0+).
      </li>
      <li>
        Otwórz pobrany plik. Jeśli system zapyta, jednorazowo włącz
        <strong class="text-ink">Zezwalaj z tego źródła</strong> dla przeglądarki.
      </li>
      <li>
        Zainstaluj Ridge i zaloguj się przez SSO — kolejne aktualizacje aplikacja
        wykryje, zweryfikuje i zainstaluje już sama.
      </li>
    </ol>
  </section>
</div>
