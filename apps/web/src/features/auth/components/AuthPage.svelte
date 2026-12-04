<script lang="ts">
  import { KeyRound, Mountain, ShieldCheck } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import { authState } from "../state/auth.svelte";
</script>

<div
  class="flex min-h-screen w-full items-center justify-center bg-canvas px-4 py-10 text-ink"
>
  <div
    class="flex w-full max-w-sm flex-col gap-6 rounded-lg border border-line bg-surface p-7 shadow-panel"
  >
    <div class="flex flex-col items-center gap-3 text-center">
      <div
        class="flex h-12 w-12 items-center justify-center rounded-md bg-accent-soft text-accent"
      >
        <Mountain size={24} />
      </div>
      <div class="flex flex-col gap-1">
        <h1 class="m-0 text-lg font-semibold tracking-tight text-ink">Ridge</h1>
        <p class="m-0 text-xs leading-relaxed text-ink-muted">
          Prywatny planer tras górskich i studio magnesów 3D. Zaloguj się przez
          konto SSO, aby uzyskać dostęp do swoich tras.
        </p>
      </div>
    </div>

    {#if authState.authError}
      <div
        role="alert"
        class="rounded-md border border-danger/35 bg-danger-soft px-3.5 py-2.5 text-xs leading-relaxed text-danger"
      >
        {authState.authError}
      </div>
    {/if}

    <Button
      variant="primary"
      size="md"
      fullWidth
      onclick={() => authState.startLogin()}
    >
      <KeyRound size={15} />
      <span>Zaloguj się przez SSO</span>
    </Button>

    <div
      class="flex items-start gap-2 rounded-md border border-line-subtle bg-elevated/45 px-3 py-2.5 text-[11px] leading-relaxed text-ink-muted"
    >
      <ShieldCheck size={14} class="mt-0.5 shrink-0 text-ink-secondary" />
      <span>
        Dostęp jest wyłącznie dla zaproszonych użytkowników. Poproś
        administratora o link rejestracyjny w serwerze SSO.
      </span>
    </div>
  </div>
</div>
