<script lang="ts">
  import { HardDrive, Map, Smartphone, Users } from "@lucide/svelte";
  import { Pressable } from "@/shared/ui";
  import type { AdminSectionId } from "../model/photoStorageStats";

  interface Props {
    activeSection: AdminSectionId;
    onSelect: (section: AdminSectionId) => void;
    usersCount: number;
    providersCount: number;
    latestMobileVersion: string | null;
    totalDiskLabel: string | null;
  }

  let {
    activeSection,
    onSelect,
    usersCount,
    providersCount,
    latestMobileVersion,
    totalDiskLabel,
  }: Props = $props();

  const items = $derived([
    {
      id: "users" as const,
      label: "Użytkownicy",
      meta: usersCount > 0 ? usersCount.toLocaleString("pl-PL") : null,
      icon: Users,
    },
    {
      id: "providers" as const,
      label: "Mapy bazowe",
      meta: providersCount > 0 ? providersCount.toLocaleString("pl-PL") : null,
      icon: Map,
    },
    {
      id: "mobile" as const,
      label: "Aplikacja mobilna",
      meta: latestMobileVersion,
      icon: Smartphone,
    },
    {
      id: "storage" as const,
      label: "Zasoby i dysk",
      meta: totalDiskLabel,
      icon: HardDrive,
    },
  ]);
</script>

<aside class="w-full shrink-0 lg:sticky lg:top-18 lg:w-56">
  <nav
    aria-label="Sekcje panelu administratora"
    class="flex gap-1.5 overflow-x-auto rounded-lg border border-line bg-surface p-1.5 lg:flex-col lg:gap-1 lg:overflow-visible lg:p-2"
  >
    {#each items as item (item.id)}
      {@const Icon = item.icon}
      {@const isActive = activeSection === item.id}
      <Pressable
        aria-current={isActive ? "page" : undefined}
        onclick={() => onSelect(item.id)}
        class={[
          "flex shrink-0 items-center justify-between gap-2.5 rounded-md border px-3 py-2 text-left text-[13px] font-medium lg:w-full",
          isActive
            ? "border-accent/30 bg-accent-soft text-accent"
            : "border-transparent text-ink-secondary hover:bg-elevated hover:text-ink",
        ]}
      >
        <span class="flex items-center gap-2.5 whitespace-nowrap">
          <Icon size={15} />
          <span>{item.label}</span>
        </span>
        {#if item.meta}
          <span
            class={[
              "rounded-full px-1.5 py-0.5 font-mono text-[10px] tabular-nums",
              isActive
                ? "bg-accent/20 text-accent"
                : "bg-elevated text-ink-muted",
            ]}
          >
            {item.meta}
          </span>
        {/if}
      </Pressable>
    {/each}
  </nav>
</aside>
