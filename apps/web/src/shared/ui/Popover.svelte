<script lang="ts">
  import type { Snippet } from "svelte";

  let {
    open = $bindable(false),
    align = "right",
    side = "bottom",
    panelClass = "w-72",
    class: className = "",
    trigger,
    children,
  }: {
    open?: boolean;
    align?: "left" | "right";
    side?: "bottom" | "top";
    panelClass?: string;
    class?: string;
    trigger: Snippet;
    children: Snippet;
  } = $props();

  let rootEl: HTMLDivElement | undefined = $state();

  $effect(() => {
    if (!open) return;

    const handlePointerDown = (e: PointerEvent) => {
      const target = e.target as HTMLElement | null;
      if (target?.closest('[role="menu"]')) return;
      if (rootEl && !rootEl.contains(target)) {
        open = false;
      }
    };

    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") open = false;
    };

    document.addEventListener("pointerdown", handlePointerDown);
    window.addEventListener("keydown", handleKeyDown);
    return () => {
      document.removeEventListener("pointerdown", handlePointerDown);
      window.removeEventListener("keydown", handleKeyDown);
    };
  });
</script>

<div bind:this={rootEl} class={["relative inline-flex", className]}>
  {@render trigger()}

  {#if open}
    <div
      class={[
        "absolute z-40 rounded-md border border-line bg-glass p-3 text-ink shadow-popover backdrop-blur-md",
        side === "bottom" ? "top-full mt-2" : "bottom-full mb-2",
        align === "right" ? "right-0" : "left-0",
        panelClass,
      ]}
    >
      {@render children()}
    </div>
  {/if}
</div>
