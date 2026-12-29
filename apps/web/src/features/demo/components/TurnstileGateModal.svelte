<script lang="ts">
  import { LoaderCircle, RefreshCw, ShieldCheck } from "@lucide/svelte";
  import { Button, Modal } from "@/shared/ui";
  import { demoStore } from "../state/demoStore.svelte";

  interface TurnstileApi {
    render: (
      container: HTMLElement,
      options: {
        sitekey: string;
        theme?: "light" | "dark" | "auto";
        language?: string;
        callback: (token: string) => void;
        "error-callback"?: () => void;
        "expired-callback"?: () => void;
      },
    ) => string;
    reset: (widgetId?: string) => void;
    remove: (widgetId?: string) => void;
  }

  function getTurnstile(): TurnstileApi | undefined {
    if (typeof window === "undefined") return undefined;
    return (window as unknown as { turnstile?: TurnstileApi }).turnstile;
  }

  const TURNSTILE_SCRIPT_ID = "ridge-cf-turnstile-script";
  const TURNSTILE_SCRIPT_SRC =
    "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";

  let widgetHost: HTMLDivElement | undefined = $state();
  let widgetId: string | null = null;
  let scriptLoading = $state(false);
  let widgetError = $state<string | null>(null);

  let scriptPromise: Promise<TurnstileApi> | null = null;

  function loadTurnstileScript(): Promise<TurnstileApi> {
    if (typeof window === "undefined") {
      return Promise.reject(new Error("Brak środowiska przeglądarki"));
    }
    const existingApi = getTurnstile();
    if (existingApi) {
      return Promise.resolve(existingApi);
    }
    if (scriptPromise) return scriptPromise;

    scriptPromise = new Promise<TurnstileApi>((resolve, reject) => {
      const existing = document.getElementById(
        TURNSTILE_SCRIPT_ID,
      ) as HTMLScriptElement | null;

      const onReady = () => {
        const api = getTurnstile();
        if (api) {
          resolve(api);
        } else {
          scriptPromise = null;
          reject(new Error("Nie udało się zainicjalizować widżetu weryfikacji."));
        }
      };

      const onError = () => {
        scriptPromise = null;
        reject(
          new Error(
            "Nie udało się wczytać weryfikacji Cloudflare Turnstile. Sprawdź połączenie lub blokery skryptów.",
          ),
        );
      };

      if (existing) {
        existing.addEventListener("load", onReady, { once: true });
        existing.addEventListener("error", onError, { once: true });
        return;
      }

      const script = document.createElement("script");
      script.id = TURNSTILE_SCRIPT_ID;
      script.src = TURNSTILE_SCRIPT_SRC;
      script.async = true;
      script.defer = true;
      script.addEventListener("load", onReady, { once: true });
      script.addEventListener("error", onError, { once: true });
      document.head.appendChild(script);
    });

    return scriptPromise;
  }

  function cleanupWidget() {
    const api = getTurnstile();
    if (widgetId && api) {
      try {
        api.remove(widgetId);
      } catch {
        // Ignore teardown errors if DOM node already detached.
      }
    }
    widgetId = null;
  }

  async function mountWidget(host: HTMLDivElement, siteKey: string) {
    cleanupWidget();
    widgetError = null;
    scriptLoading = true;
    try {
      const api = await loadTurnstileScript();
      if (!demoStore.gate.modalOpen || widgetHost !== host) return;
      widgetId = api.render(host, {
        sitekey: siteKey,
        theme: "dark",
        language: "pl",
        callback: (token: string) => {
          widgetError = null;
          void demoStore.submitTurnstileToken(token);
        },
        "error-callback": () => {
          widgetError =
            "Weryfikacja nie powiodła się. Odśwież widżet i spróbuj ponownie.";
        },
        "expired-callback": () => {
          widgetError = "Weryfikacja wygasła. Potwierdź ponownie.";
        },
      });
    } catch (err) {
      widgetError =
        err instanceof Error
          ? err.message
          : "Nie udało się uruchomić weryfikacji.";
    } finally {
      scriptLoading = false;
    }
  }

  function retryWidget() {
    widgetError = null;
    const api = getTurnstile();
    if (widgetId && api) {
      api.reset(widgetId);
      return;
    }
    const siteKey = demoStore.turnstileSiteKey;
    if (widgetHost && siteKey) {
      void mountWidget(widgetHost, siteKey);
    }
  }

  $effect(() => {
    const open = demoStore.gate.modalOpen;
    const host = widgetHost;
    const siteKey = demoStore.turnstileSiteKey;
    if (!open || !host || !siteKey) {
      cleanupWidget();
      return;
    }
    void mountWidget(host, siteKey);
    return () => cleanupWidget();
  });

  const reasonCopy = $derived(
    demoStore.gate.reason === "routing"
      ? "Aby wyznaczać własne trasy po szlakach w trybie demo, potwierdź jednorazowo, że jesteś człowiekiem."
      : "Aby pobrać dane wysokościowe dla własnej trasy lub pliku GPX w Studio 3D, potwierdź jednorazowo, że jesteś człowiekiem.",
  );

  const displayedError = $derived(demoStore.gate.error ?? widgetError);
</script>

<Modal
  open={demoStore.gate.modalOpen}
  title="Jednorazowa weryfikacja trybu demo"
  dismissible={!demoStore.gate.isSubmitting}
  onClose={() => demoStore.cancelTurnstileGate()}
>
  <div class="flex flex-col gap-3.5">
    <div class="flex items-start gap-2.5 text-xs leading-relaxed text-ink-secondary">
      <ShieldCheck size={18} class="mt-0.5 shrink-0 text-accent" />
      <p class="m-0">
        {reasonCopy} Weryfikacja obowiązuje przez całą sesję ({Math.round(
          demoStore.config.sessionTtlSecs / 60,
        )} min) — gotowe trasy pokazowe działają bez limitów i bez weryfikacji.
      </p>
    </div>

    <div
      class="flex min-h-[72px] flex-col items-center justify-center rounded-md border border-line-subtle bg-canvas/70 px-3 py-2"
    >
      {#if scriptLoading}
        <div class="flex items-center gap-2 text-xs text-ink-muted">
          <LoaderCircle size={15} class="animate-spin text-accent" />
          <span>Ładowanie weryfikacji...</span>
        </div>
      {/if}
      <div bind:this={widgetHost} class="flex justify-center"></div>
      {#if demoStore.gate.isSubmitting}
        <div class="mt-2 flex items-center gap-2 text-xs text-ink-muted">
          <LoaderCircle size={13} class="animate-spin text-accent" />
          <span>Aktywowanie sesji demo...</span>
        </div>
      {/if}
    </div>

    {#if displayedError}
      <div
        role="alert"
        class="flex items-center justify-between gap-2 rounded-sm border border-danger/35 bg-danger-soft px-2.5 py-2 text-xs text-danger"
      >
        <span>{displayedError}</span>
        <Button
          size="xs"
          variant="ghost"
          onclick={retryWidget}
          disabled={demoStore.gate.isSubmitting}
          class="shrink-0 text-danger"
        >
          <RefreshCw size={12} />
          <span>Ponów</span>
        </Button>
      </div>
    {/if}
  </div>

  {#snippet footer()}
    <Button
      variant="secondary"
      size="sm"
      onclick={() => demoStore.cancelTurnstileGate()}
      disabled={demoStore.gate.isSubmitting}
    >
      Anuluj
    </Button>
  {/snippet}
</Modal>
