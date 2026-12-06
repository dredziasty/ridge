<script lang="ts">
  import type { Snippet } from "svelte";
  import { X } from "@lucide/svelte";

  let {
    open = $bindable(false),
    title,
    size = "sm",
    dismissible = true,
    onClose,
    children,
    footer,
  }: {
    open: boolean;
    title: string;
    size?: "sm" | "md" | "lg" | "xl";
    dismissible?: boolean;
    onClose?: () => void;
    children?: Snippet;
    footer?: Snippet;
  } = $props();

  const sizeClass: Record<"sm" | "md" | "lg" | "xl", string> = {
    sm: "w-[min(400px,calc(100vw-32px))]",
    md: "w-[min(480px,calc(100vw-32px))]",
    lg: "w-[min(560px,calc(100vw-32px))]",
    xl: "w-[min(820px,calc(100vw-32px))]",
  };

  let dialogEl: HTMLDialogElement | undefined = $state();

  function close() {
    if (!dismissible) return;
    open = false;
    onClose?.();
  }

  function handleCancel(e: Event) {
    if (!dismissible) {
      e.preventDefault();
      return;
    }
    open = false;
    onClose?.();
  }

  $effect(() => {
    const el = dialogEl;
    if (!el) return;

    if (open && !el.open) {
      el.showModal();
    } else if (!open && el.open) {
      el.close();
    }

    const handleBackdropClick = (e: MouseEvent) => {
      if (e.target === el) close();
    };

    el.addEventListener("click", handleBackdropClick);
    return () => el.removeEventListener("click", handleBackdropClick);
  });
</script>

<dialog
  bind:this={dialogEl}
  oncancel={handleCancel}
  class={[
    "m-auto rounded-lg border border-line bg-surface p-0 text-ink shadow-popover backdrop:bg-black/65 backdrop:backdrop-blur-[3px]",
    sizeClass[size],
  ]}
>
  {#if open}
    <div class="flex max-h-[90vh] flex-col">
      <header
        class="flex shrink-0 items-center justify-between gap-3 border-b border-line-subtle px-4 py-3"
      >
        <h3 class="m-0 text-sm font-semibold text-ink">{title}</h3>
        {#if dismissible}
          <button
            type="button"
            onclick={close}
            aria-label="Zamknij"
            class="flex h-7 w-7 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
          >
            <X size={16} />
          </button>
        {/if}
      </header>

      <div class="overflow-y-auto px-4 py-3.5 text-[13px] leading-relaxed text-ink-secondary">
        {@render children?.()}
      </div>

      {#if footer}
        <footer
          class="flex shrink-0 items-center justify-end gap-2 border-t border-line-subtle px-4 py-3"
        >
          {@render footer()}
        </footer>
      {/if}
    </div>
  {/if}
</dialog>
