<script lang="ts">
  import { onDestroy } from "svelte";

  let {
    label,
    value = $bindable(),
    min,
    max,
    step = 1,
    inputStep,
    precision,
    unit,
    showSign = false,
    zeroLabel,
    displayValue,
    hint,
    disabled = false,
    editable = true,
    layout = "stacked",
    rangeClass = "",
    onDragChange,
  }: {
    label: string;
    value: number;
    min: number;
    max: number;
    step?: number;
    inputStep?: number;
    precision?: number;
    unit?: string;
    showSign?: boolean;
    zeroLabel?: string;
    displayValue?: string;
    hint?: string;
    disabled?: boolean;
    editable?: boolean;
    layout?: "stacked" | "inline";
    rangeClass?: string;
    onDragChange?: (dragging: boolean) => void;
  } = $props();

  const inputId = $props.id();

  let dragging = false;
  let isEditing = $state(false);
  let draftText = $state("");

  function decimalsOf(n: number): number {
    if (!Number.isFinite(n) || n <= 0) return 0;
    const s = n.toString().toLowerCase();
    if (s.includes("e-")) {
      return Number(s.split("e-")[1]) || 0;
    }
    const dot = s.indexOf(".");
    return dot === -1 ? 0 : s.length - dot - 1;
  }

  function clamp(v: number): number {
    return Math.min(max, Math.max(min, v));
  }

  function roundTo(v: number, decimals: number): number {
    const factor = 10 ** decimals;
    const rounded = Math.round(v * factor) / factor;
    return Object.is(rounded, -0) ? 0 : rounded;
  }

  let stepDecimals = $derived(decimalsOf(step));
  let baseInputStep = $derived(inputStep ?? step);
  let displayDecimals = $derived(precision ?? stepDecimals);
  let maxDecimals = $derived(
    Math.max(displayDecimals, decimalsOf(baseInputStep), 2),
  );

  function formatNumber(val: number, forEdit: boolean): string {
    const safe = Number.isFinite(val) ? val : min;
    const rounded = roundTo(safe, maxDecimals);

    if (!forEdit && zeroLabel !== undefined && rounded === 0) {
      return zeroLabel;
    }

    const fixed = rounded.toFixed(displayDecimals);
    const numText =
      Math.abs(rounded - Number(fixed)) < 1e-9
        ? fixed
        : String(Number(rounded.toFixed(maxDecimals)));

    if (!forEdit && showSign && rounded > 0) {
      return `+${numText}`;
    }
    return numText;
  }

  let idleText = $derived(formatNumber(value, false));
  let showingZeroLabel = $derived(
    !isEditing &&
      zeroLabel !== undefined &&
      roundTo(Number.isFinite(value) ? value : min, maxDecimals) === 0,
  );
  let shownText = $derived(isEditing ? draftText : idleText);

  let inputWidthCh = $derived.by(() => {
    const samples = [
      formatNumber(min, false),
      formatNumber(max, false),
      shownText,
      zeroLabel ?? "",
    ];
    const longest = Math.max(3, ...samples.map((s) => s.length));
    return Math.min(9, longest + 1);
  });

  function parseNumeric(raw: string): number | null {
    let cleaned = raw.trim().replace(/,/g, ".").replace(/\s+/g, "");
    if (unit && cleaned.endsWith(unit)) {
      cleaned = cleaned.slice(0, -unit.length).trim();
    }
    if (cleaned === "" || cleaned === "-" || cleaned === "+" || cleaned === ".") {
      return null;
    }
    const parsed = Number(cleaned);
    return Number.isFinite(parsed) ? parsed : null;
  }

  function commitDraft() {
    const parsed = parseNumeric(draftText);
    if (parsed === null) {
      draftText = formatNumber(value, true);
      return;
    }
    const next = roundTo(clamp(parsed), maxDecimals);
    value = next;
    draftText = formatNumber(next, true);
  }

  function handleInputFocus(e: FocusEvent & { currentTarget: HTMLInputElement }) {
    if (disabled) return;
    isEditing = true;
    draftText = formatNumber(value, true);
    const el = e.currentTarget;
    queueMicrotask(() => {
      if (document.activeElement === el) {
        el.select();
      }
    });
  }

  function handleInputBlur() {
    if (!isEditing) return;
    commitDraft();
    isEditing = false;
  }

  function handleInputKeyDown(
    e: KeyboardEvent & { currentTarget: HTMLInputElement },
  ) {
    if (e.key === "Enter") {
      e.preventDefault();
      e.stopPropagation();
      commitDraft();
      isEditing = false;
      e.currentTarget.blur();
      return;
    }

    if (e.key === "Escape") {
      e.preventDefault();
      e.stopPropagation();
      isEditing = false;
      draftText = formatNumber(value, false);
      e.currentTarget.blur();
      return;
    }

    if (e.key === "ArrowUp" || e.key === "ArrowDown") {
      e.preventDefault();
      e.stopPropagation();
      const dir = e.key === "ArrowUp" ? 1 : -1;
      let delta = baseInputStep;
      if (e.shiftKey) {
        delta = baseInputStep * 10;
      } else if (e.altKey) {
        delta =
          baseInputStep >= 1
            ? Math.max(0.1, baseInputStep / 10)
            : Math.max(0.01, baseInputStep / 10);
      }

      const current = parseNumeric(draftText) ?? value;
      const decimals = Math.max(maxDecimals, decimalsOf(delta));
      const next = roundTo(clamp(current + dir * delta), decimals);
      value = next;
      draftText = formatNumber(next, true);
    }
  }

  function handleRangeInput(e: Event & { currentTarget: HTMLInputElement }) {
    const raw = e.currentTarget.valueAsNumber;
    if (!Number.isFinite(raw)) return;
    const snapped =
      step > 0 ? min + Math.round((raw - min) / step) * step : raw;
    value = roundTo(clamp(snapped), stepDecimals);
  }

  function endDrag() {
    if (!dragging) return;
    dragging = false;
    window.removeEventListener("pointerup", endDrag);
    window.removeEventListener("pointercancel", endDrag);
    window.removeEventListener("blur", endDrag);
    onDragChange?.(false);
  }

  function handlePointerDown() {
    if (disabled || !onDragChange || dragging) return;
    dragging = true;
    onDragChange(true);
    window.addEventListener("pointerup", endDrag);
    window.addEventListener("pointercancel", endDrag);
    window.addEventListener("blur", endDrag);
  }

  onDestroy(endDrag);
</script>

{#snippet valueField(gapClass: string)}
  {#if editable}
    <div
      class={[
        "inline-flex h-6 items-center rounded-sm border border-line-subtle bg-elevated/70 px-1.5 transition-colors",
        gapClass,
        "hover:border-line focus-within:border-accent focus-within:bg-elevated",
        disabled && "opacity-40 pointer-events-none",
      ]}
    >
      <input
        id={inputId}
        type="text"
        inputmode="decimal"
        autocomplete="off"
        spellcheck="false"
        {disabled}
        value={shownText}
        onfocus={handleInputFocus}
        oninput={(e) => (draftText = e.currentTarget.value)}
        onblur={handleInputBlur}
        onkeydown={handleInputKeyDown}
        style={`width: ${inputWidthCh}ch`}
        class="bg-transparent text-right font-mono text-xs font-semibold text-ink tabular-nums outline-none"
      />
      {#if unit && !showingZeroLabel}
        <span class="font-mono text-[11px] text-ink-muted select-none">
          {unit}
        </span>
      {/if}
    </div>
  {:else}
    <span class="font-mono font-semibold text-ink tabular-nums">
      {displayValue ?? `${idleText}${unit ? ` ${unit}` : ""}`}
    </span>
  {/if}
{/snippet}

{#snippet rangeControl(extraClass: string)}
  <input
    type="range"
    value={clamp(value)}
    {min}
    {max}
    step="any"
    {disabled}
    aria-label={label}
    aria-valuemin={min}
    aria-valuemax={max}
    aria-valuenow={value}
    onpointerdown={handlePointerDown}
    oninput={handleRangeInput}
    class={["ridge-range", extraClass]}
  />
{/snippet}

{#if layout === "inline"}
  <div class="flex items-center gap-2 px-1 text-xs text-ink-secondary">
    <label for={inputId} class="select-none">{label}</label>
    {@render rangeControl(rangeClass || "w-24")}
    {@render valueField("gap-0.5")}
  </div>
{:else}
  <div class="flex flex-col gap-1.5">
    <div class="flex items-center justify-between gap-2 text-xs">
      <label for={inputId} class="text-ink-secondary select-none">
        {label}
      </label>
      {@render valueField("gap-1")}
    </div>

    {@render rangeControl(`w-full ${rangeClass}`.trim())}

    {#if hint}
      <span class="text-[11px] leading-snug text-ink-muted">{hint}</span>
    {/if}
  </div>
{/if}
