<script lang="ts" generics="T extends string | number = string">
  import type { Snippet } from "svelte";
  import type { HTMLInputAttributes } from "svelte/elements";

  type Size = "sm" | "md";
  type Layout = "stacked" | "inline";
  type Align = "left" | "right";
  type InputType =
    | "text"
    | "number"
    | "date"
    | "search"
    | "email"
    | "password"
    | "url"
    | "tel"
    | "time";

  let {
    value = $bindable(),
    label,
    hint,
    error,
    type = "text",
    size = "md",
    layout = "stacked",
    mono = false,
    align = "left",
    disabled = false,
    id,
    class: className = "",
    fieldClass = "",
    inputClass = "",
    leading,
    trailing,
    oninput,
    ...rest
  }: Omit<HTMLInputAttributes, "size" | "value" | "class" | "type"> & {
    value: T;
    label?: string;
    hint?: string;
    error?: string | null;
    type?: InputType;
    size?: Size;
    layout?: Layout;
    mono?: boolean;
    align?: Align;
    class?: string;
    fieldClass?: string;
    inputClass?: string;
    leading?: Snippet;
    trailing?: Snippet;
  } = $props();

  const generatedId = $props.id();
  let inputId = $derived(id ?? generatedId);
  let hasError = $derived(Boolean(error));
  let messageId = $derived(error || hint ? `${inputId}-msg` : undefined);

  const sizeClasses: Record<Size, string> = {
    sm: "h-8 px-2.5 gap-1.5 text-xs",
    md: "h-9 px-2.5 gap-2 text-[13px]",
  };

  function handleTextInput(
    e: Event & { currentTarget: EventTarget & HTMLInputElement },
  ) {
    value = e.currentTarget.value as T;
    oninput?.(e);
  }
</script>

{#snippet inputBox(fullWidth: boolean)}
  <div
    class={[
      "flex items-center rounded-sm border transition-colors duration-120",
      fullWidth && "w-full",
      sizeClasses[size],
      disabled
        ? "border-line-subtle bg-elevated/50 text-ink-muted opacity-50 cursor-not-allowed"
        : hasError
          ? "border-danger bg-elevated text-ink focus-within:border-danger focus-within:ring-2 focus-within:ring-danger/25"
          : "border-line bg-elevated text-ink hover:border-line-strong focus-within:border-accent focus-within:ring-2 focus-within:ring-accent/25",
      fieldClass,
    ]}
  >
    {#if leading}
      <span class="flex shrink-0 items-center text-ink-muted">
        {@render leading()}
      </span>
    {/if}

    {#if type === "number"}
      <input
        id={inputId}
        type="number"
        bind:value
        {disabled}
        {oninput}
        aria-invalid={hasError ? true : undefined}
        aria-describedby={messageId}
        class={[
          "h-full w-full min-w-0 flex-1 bg-transparent text-inherit placeholder:text-ink-muted outline-none disabled:cursor-not-allowed",
          mono && "font-mono",
          align === "right" && "text-right tabular-nums",
          inputClass,
        ]}
        {...rest}
      />
    {:else}
      <input
        id={inputId}
        {type}
        value={value ?? ""}
        oninput={handleTextInput}
        {disabled}
        aria-invalid={hasError ? true : undefined}
        aria-describedby={messageId}
        class={[
          "h-full w-full min-w-0 flex-1 bg-transparent text-inherit placeholder:text-ink-muted outline-none disabled:cursor-not-allowed",
          mono && "font-mono",
          align === "right" && "text-right tabular-nums",
          inputClass,
        ]}
        {...rest}
      />
    {/if}

    {#if trailing}
      <span class="flex shrink-0 items-center">
        {@render trailing()}
      </span>
    {/if}
  </div>
{/snippet}

{#snippet feedback()}
  {#if error}
    <span id={messageId} class="text-[11px] leading-snug text-danger">
      {error}
    </span>
  {:else if hint}
    <span id={messageId} class="text-[11px] leading-snug text-ink-muted">
      {hint}
    </span>
  {/if}
{/snippet}

{#if layout === "inline" && label}
  <div class={["flex flex-col gap-1", className]}>
    <div class="flex items-center justify-between gap-2">
      <label
        for={inputId}
        class="text-xs font-medium text-ink-secondary select-none"
      >
        {label}
      </label>
      {@render inputBox(false)}
    </div>
    {@render feedback()}
  </div>
{:else}
  <div class={["flex flex-col gap-1.5", className]}>
    {#if label}
      <label
        for={inputId}
        class="text-xs font-medium text-ink-secondary select-none"
      >
        {label}
      </label>
    {/if}
    {@render inputBox(true)}
    {@render feedback()}
  </div>
{/if}
