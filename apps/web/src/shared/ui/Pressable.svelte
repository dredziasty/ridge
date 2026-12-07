<script lang="ts">
  import type { Snippet } from "svelte";
  import type { HTMLButtonAttributes } from "svelte/elements";

  let {
    ref = $bindable<HTMLButtonElement | undefined>(),
    class: className = "",
    type = "button",
    children,
    ...rest
  }: HTMLButtonAttributes & {
    ref?: HTMLButtonElement | undefined;
    class?: HTMLButtonAttributes["class"];
    children?: Snippet;
  } = $props();
</script>

<button
  bind:this={ref}
  {type}
  class={[
    "cursor-pointer transition-colors duration-120",
    "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent/60",
    "disabled:cursor-default",
    className,
  ]}
  {...rest}
>
  {@render children?.()}
</button>
