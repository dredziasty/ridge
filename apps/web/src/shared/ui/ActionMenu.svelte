<script lang="ts">
  import type { Component } from "svelte";
  import { EllipsisVertical } from "@lucide/svelte";

  export interface ActionMenuItem {
    id: string;
    label: string;
    icon?: Component<{ size?: number; class?: string }>;
    badge?: string;
    tone?: "default" | "accent" | "danger";
    disabled?: boolean;
    separatorBefore?: boolean;
    onclick: () => void;
  }

  let {
    items,
    label = "Więcej akcji",
    preferredSide = "bottom",
    triggerClass = "h-7 w-7",
    menuWidthClass = "w-52",
  }: {
    items: ActionMenuItem[];
    label?: string;
    preferredSide?: "bottom" | "top";
    triggerClass?: string;
    menuWidthClass?: string;
  } = $props();

  let open = $state(false);
  let triggerEl: HTMLButtonElement | undefined = $state();
  let menuEl: HTMLDivElement | undefined = $state();
  let menuStyle = $state("");

  function portal(node: HTMLElement) {
    document.body.appendChild(node);
    return {
      destroy() {
        node.remove();
      },
    };
  }

  function computePosition() {
    if (!triggerEl) return;
    const rect = triggerEl.getBoundingClientRect();
    const estimatedHeight = Math.min(320, items.length * 36 + 16);
    const spaceBelow = window.innerHeight - rect.bottom;
    const spaceAbove = rect.top;

    const openUp =
      preferredSide === "top"
        ? spaceAbove >= estimatedHeight || spaceAbove > spaceBelow
        : spaceBelow < estimatedHeight + 12 && spaceAbove > spaceBelow;

    const rightOffset = Math.max(8, window.innerWidth - rect.right);

    if (openUp) {
      const bottomOffset = Math.max(8, window.innerHeight - rect.top + 6);
      menuStyle = `right: ${rightOffset}px; bottom: ${bottomOffset}px;`;
    } else {
      const topOffset = Math.max(8, rect.bottom + 6);
      menuStyle = `right: ${rightOffset}px; top: ${topOffset}px;`;
    }
  }

  function toggle(e: MouseEvent) {
    e.stopPropagation();
    if (open) {
      open = false;
      return;
    }
    computePosition();
    open = true;
  }

  function handleSelect(item: ActionMenuItem) {
    if (item.disabled) return;
    open = false;
    item.onclick();
  }

  $effect(() => {
    if (!open) return;

    const onPointerDown = (e: PointerEvent) => {
      const target = e.target as Node | null;
      if (
        (triggerEl && target && triggerEl.contains(target)) ||
        (menuEl && target && menuEl.contains(target))
      ) {
        return;
      }
      open = false;
    };

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        e.stopPropagation();
        open = false;
        triggerEl?.focus();
      }
    };

    const onScroll = (e: Event) => {
      if (menuEl && e.target instanceof Node && menuEl.contains(e.target)) {
        return;
      }
      open = false;
    };

    const onResize = () => {
      open = false;
    };

    document.addEventListener("pointerdown", onPointerDown, true);
    window.addEventListener("keydown", onKeyDown, true);
    window.addEventListener("scroll", onScroll, true);
    window.addEventListener("resize", onResize);

    return () => {
      document.removeEventListener("pointerdown", onPointerDown, true);
      window.removeEventListener("keydown", onKeyDown, true);
      window.removeEventListener("scroll", onScroll, true);
      window.removeEventListener("resize", onResize);
    };
  });
</script>

<button
  bind:this={triggerEl}
  type="button"
  onclick={toggle}
  title={label}
  aria-label={label}
  aria-haspopup="menu"
  aria-expanded={open}
  class={[
    "inline-flex shrink-0 items-center justify-center rounded-sm transition-colors cursor-pointer",
    "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
    open
      ? "bg-elevated text-ink"
      : "text-ink-muted hover:bg-hover hover:text-ink",
    triggerClass,
  ]}
>
  <EllipsisVertical size={14} />
</button>

{#if open}
  <div
    use:portal
    bind:this={menuEl}
    role="menu"
    aria-label={label}
    style={menuStyle}
    class={[
      "fixed z-50 overflow-hidden rounded-md border border-line bg-glass p-1 text-ink shadow-popover backdrop-blur-md",
      menuWidthClass,
    ]}
  >
    {#each items as item (item.id)}
      {#if item.separatorBefore}
        <div class="my-1 h-px bg-line-subtle" role="separator"></div>
      {/if}
      {@const Icon = item.icon}
      <button
        type="button"
        role="menuitem"
        disabled={item.disabled}
        onclick={() => handleSelect(item)}
        class={[
          "flex w-full items-center justify-between gap-2 rounded-sm px-2.5 py-1.5 text-left text-xs font-medium transition-colors cursor-pointer",
          "disabled:pointer-events-none disabled:opacity-40",
          item.tone === "danger"
            ? "text-danger hover:bg-danger-soft"
            : item.tone === "accent"
              ? "text-accent hover:bg-accent-soft"
              : "text-ink-secondary hover:bg-elevated hover:text-ink",
        ]}
      >
        <span class="flex min-w-0 items-center gap-2">
          {#if Icon}
            <Icon size={13} class="shrink-0" />
          {/if}
          <span class="truncate">{item.label}</span>
        </span>
        {#if item.badge}
          <span
            class="shrink-0 rounded-sm bg-accent-soft px-1.5 py-0.5 font-mono text-[10px] text-accent"
          >
            {item.badge}
          </span>
        {/if}
      </button>
    {/each}
  </div>
{/if}
