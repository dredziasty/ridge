<script lang="ts">
  import { ChartColumn, PanelLeftClose, Settings, Smartphone } from "@lucide/svelte";
  import { navigateTo, preloadRoute } from "@/shared/navigation";
  import { Badge, Button, RidgeLogo, SegmentedControl } from "@/shared/ui";
  import UserMenu from "@/features/auth/components/UserMenu.svelte";
  import { authState } from "@/features/auth/state/auth.svelte";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";

  export type WorkspaceTab = "routes" | "plan";

  let {
    activeTab = $bindable<WorkspaceTab>("routes"),
    onCollapse,
  }: {
    activeTab: WorkspaceTab;
    onCollapse: () => void;
  } = $props();

  const tabOptions = [
    { value: "routes", label: "Trasy" },
    { value: "plan", label: "Planuj" },
  ] as const;
</script>

<header
  class="flex items-center justify-between gap-2 border-b border-line-subtle px-3.5 py-2.5"
>
  <div class="flex items-center gap-2">
    <RidgeLogo variant="tile" size={28} />
    <span class="text-sm font-semibold tracking-tight text-ink">Ridge</span>
    {#if demoStore.isDemoActive}
      <Badge tone="accent">Demo</Badge>
    {/if}
  </div>

  <div class="flex items-center gap-1">
    {#if !demoStore.isDemoActive}
      <Button
        size="icon"
        variant="ghost"
        onclick={() => navigateTo("/dashboard")}
        onpointerenter={() => void preloadRoute("/dashboard")}
        title="Statystyki wycieczek"
        aria-label="Statystyki wycieczek"
        class="h-8 w-8"
      >
        <ChartColumn size={15} />
      </Button>
      <Button
        size="icon"
        variant="ghost"
        onclick={() => navigateTo("/app")}
        onpointerenter={() => void preloadRoute("/app")}
        title="Aplikacja na Androida"
        aria-label="Aplikacja na Androida"
        class="h-8 w-8"
      >
        <Smartphone size={15} />
      </Button>
      {#if authState.isAdmin}
        <Button
          size="icon"
          variant="ghost"
          onclick={() => navigateTo("/admin")}
          onpointerenter={() => void preloadRoute("/admin")}
          title="Panel administratora"
          aria-label="Panel administratora"
          class="h-8 w-8"
        >
          <Settings size={15} />
        </Button>
      {/if}
      <UserMenu />
    {/if}
    <Button
      size="icon"
      variant="ghost"
      onclick={onCollapse}
      title="Zwiń panel"
      aria-label="Zwiń panel"
      class="h-8 w-8"
    >
      <PanelLeftClose size={15} />
    </Button>
  </div>
</header>

<div class="border-b border-line-subtle px-3.5 py-2.5">
  <SegmentedControl bind:value={activeTab} options={tabOptions} size="sm" />
</div>
