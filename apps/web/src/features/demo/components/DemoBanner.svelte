<script lang="ts">
  import { LogIn } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import { authState } from "@/features/auth/state/auth.svelte";

  let {
    class: className = "",
  }: {
    class?: string;
  } = $props();
</script>

<div
  role="status"
  class={[
    "pointer-events-auto inline-flex items-center gap-2 rounded-md border border-accent/35 bg-glass/95 px-2.5 py-1 text-[11px] text-ink-secondary shadow-panel backdrop-blur-md",
    className,
  ]}
>
  <span class="inline-flex items-center gap-1.5 font-medium text-ink">
    <span class="h-1.5 w-1.5 rounded-full bg-accent"></span>
    <span>Tryb demo</span>
  </span>
  {#if authState.authAvailable}
    <Button
      variant="ghost"
      size="xs"
      onclick={() => authState.startLogin()}
      title="Zaloguj się na swoje konto SSO"
      class="h-6 px-1.5 text-[11px] text-ink-secondary hover:text-ink"
    >
      <LogIn size={11} />
      <span>Zaloguj</span>
    </Button>
  {/if}
</div>
