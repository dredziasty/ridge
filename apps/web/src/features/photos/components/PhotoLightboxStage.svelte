<script lang="ts">
  import {
    ChevronLeft,
    ChevronRight,
    Maximize2,
    Minimize2,
    PanelRightClose,
    PanelRightOpen,
    ZoomIn,
    ZoomOut,
  } from "@lucide/svelte";

  const MIN_SCALE = 1;
  const MAX_SCALE = 5;
  const ZOOM_STEP = 1.35;

  let {
    src,
    alt,
    photoId,
    naturalWidth = 0,
    naturalHeight = 0,
    photoIndex,
    totalCount,
    showInfoPanel,
    isFullscreen,
    onPrev,
    onNext,
    onToggleInfoPanel,
    onToggleFullscreen,
  }: {
    src: string;
    alt: string;
    photoId: string;
    naturalWidth?: number;
    naturalHeight?: number;
    photoIndex: number;
    totalCount: number;
    showInfoPanel: boolean;
    isFullscreen: boolean;
    onPrev: () => void;
    onNext: () => void;
    onToggleInfoPanel: () => void;
    onToggleFullscreen: () => void;
  } = $props();

  let stageEl: HTMLDivElement | undefined = $state();
  let imgEl: HTMLImageElement | undefined = $state();
  let scale = $state(1);
  let panX = $state(0);
  let panY = $state(0);
  let isDragging = $state(false);
  let animateTransform = $state(false);

  let lastPhotoId: string | null = null;
  let activePointers = new Map<number, { x: number; y: number }>();
  let dragLast = { x: 0, y: 0 };
  let pinchStartDist = 0;
  let pinchStartScale = 1;

  $effect(() => {
    if (photoId === lastPhotoId) return;
    lastPhotoId = photoId;
    scale = 1;
    panX = 0;
    panY = 0;
    isDragging = false;
    animateTransform = false;
    activePointers.clear();
  });

  function clampPan(nextX: number, nextY: number, nextScale: number): [number, number] {
    if (nextScale <= 1 || !stageEl) return [0, 0];
    const stageW = stageEl.clientWidth;
    const stageH = stageEl.clientHeight;
    const natW = imgEl?.naturalWidth || naturalWidth || stageW;
    const natH = imgEl?.naturalHeight || naturalHeight || stageH;
    const imgRatio = natW / Math.max(1, natH);
    const stageRatio = stageW / Math.max(1, stageH);

    const fittedW = imgRatio > stageRatio ? stageW : stageH * imgRatio;
    const fittedH = imgRatio > stageRatio ? stageW / imgRatio : stageH;

    const maxX = Math.max(0, (fittedW * nextScale - stageW) / 2);
    const maxY = Math.max(0, (fittedH * nextScale - stageH) / 2);
    return [
      Math.max(-maxX, Math.min(maxX, nextX)),
      Math.max(-maxY, Math.min(maxY, nextY)),
    ];
  }

  function applyZoom(targetScale: number, anchor?: { clientX: number; clientY: number }, smooth = false) {
    const clamped = Math.max(MIN_SCALE, Math.min(MAX_SCALE, targetScale));
    animateTransform = smooth;

    if (clamped <= 1.01) {
      scale = 1;
      panX = 0;
      panY = 0;
      return;
    }

    let nextX = panX;
    let nextY = panY;
    if (anchor && stageEl) {
      const rect = stageEl.getBoundingClientRect();
      const dx = anchor.clientX - (rect.left + rect.width / 2);
      const dy = anchor.clientY - (rect.top + rect.height / 2);
      const ix = (dx - panX) / scale;
      const iy = (dy - panY) / scale;
      nextX = dx - ix * clamped;
      nextY = dy - iy * clamped;
    } else {
      const ratio = clamped / scale;
      nextX = panX * ratio;
      nextY = panY * ratio;
    }

    const [cx, cy] = clampPan(nextX, nextY, clamped);
    scale = clamped;
    panX = cx;
    panY = cy;
  }

  export function zoomIn() {
    applyZoom(scale * ZOOM_STEP, undefined, true);
  }

  export function zoomOut() {
    applyZoom(scale / ZOOM_STEP, undefined, true);
  }

  export function resetZoom() {
    applyZoom(1, undefined, true);
  }

  function handleWheel(e: WheelEvent) {
    e.preventDefault();
    const factor = Math.exp(-e.deltaY * 0.0022);
    applyZoom(scale * factor, { clientX: e.clientX, clientY: e.clientY }, false);
  }

  function handleDoubleClick(e: MouseEvent) {
    if ((e.target as HTMLElement | null)?.closest("button")) return;
    if (scale > 1.05) {
      applyZoom(1, undefined, true);
    } else {
      applyZoom(2.5, { clientX: e.clientX, clientY: e.clientY }, true);
    }
  }

  function pointerDistance(): number {
    const pts = Array.from(activePointers.values());
    if (pts.length < 2) return 0;
    return Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
  }

  function pointerMidpoint(): { clientX: number; clientY: number } {
    const pts = Array.from(activePointers.values());
    return {
      clientX: (pts[0].x + pts[1].x) / 2,
      clientY: (pts[0].y + pts[1].y) / 2,
    };
  }

  function handlePointerDown(e: PointerEvent) {
    if (e.button !== 0 && e.pointerType === "mouse") return;
    if ((e.target as HTMLElement | null)?.closest("button")) return;

    stageEl?.setPointerCapture(e.pointerId);
    activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY });

    if (activePointers.size === 2) {
      pinchStartDist = Math.max(1, pointerDistance());
      pinchStartScale = scale;
      isDragging = false;
      animateTransform = false;
    } else if (activePointers.size === 1 && scale > 1) {
      isDragging = true;
      animateTransform = false;
      dragLast = { x: e.clientX, y: e.clientY };
    }
  }

  function handlePointerMove(e: PointerEvent) {
    if (!activePointers.has(e.pointerId)) return;
    activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY });

    if (activePointers.size === 2 && pinchStartDist > 0) {
      const dist = pointerDistance();
      const target = pinchStartScale * (dist / pinchStartDist);
      applyZoom(target, pointerMidpoint(), false);
      return;
    }

    if (isDragging && activePointers.size === 1 && scale > 1) {
      const dx = e.clientX - dragLast.x;
      const dy = e.clientY - dragLast.y;
      dragLast = { x: e.clientX, y: e.clientY };
      const [cx, cy] = clampPan(panX + dx, panY + dy, scale);
      panX = cx;
      panY = cy;
    }
  }

  function handlePointerUp(e: PointerEvent) {
    activePointers.delete(e.pointerId);
    if (activePointers.size < 2) {
      pinchStartDist = 0;
    }
    if (activePointers.size === 0) {
      isDragging = false;
    }
  }

  let zoomPercent = $derived(Math.round(scale * 100));
  let isZoomed = $derived(scale > 1.01);
</script>

<div
  bind:this={stageEl}
  role="application"
  aria-label="Obszar podglądu i powiększania zdjęcia"
  onwheel={handleWheel}
  ondblclick={handleDoubleClick}
  onpointerdown={handlePointerDown}
  onpointermove={handlePointerMove}
  onpointerup={handlePointerUp}
  onpointercancel={handlePointerUp}
  class={[
    "relative flex min-h-0 min-w-0 flex-1 touch-none items-center justify-center overflow-hidden bg-canvas/95 p-3 md:p-4",
    isZoomed ? (isDragging ? "cursor-grabbing" : "cursor-grab") : "cursor-zoom-in",
  ]}
>
  <img
    bind:this={imgEl}
    {src}
    {alt}
    draggable="false"
    class={[
      "h-full w-full select-none object-contain will-change-transform",
      animateTransform && "transition-transform duration-150 ease-out",
    ]}
    style={`transform: translate3d(${panX}px, ${panY}px, 0) scale(${scale});`}
  />

  {#if totalCount > 1}
    <button
      type="button"
      onclick={onPrev}
      aria-label="Poprzednie zdjęcie"
      title="Poprzednie zdjęcie (←)"
      class="absolute top-1/2 left-3 flex h-10 w-10 -translate-y-1/2 items-center justify-center rounded-full border border-line bg-glass text-ink shadow-md transition-colors hover:bg-elevated cursor-pointer"
    >
      <ChevronLeft size={20} />
    </button>
    <button
      type="button"
      onclick={onNext}
      aria-label="Następne zdjęcie"
      title="Następne zdjęcie (→)"
      class="absolute top-1/2 right-3 flex h-10 w-10 -translate-y-1/2 items-center justify-center rounded-full border border-line bg-glass text-ink shadow-md transition-colors hover:bg-elevated cursor-pointer"
    >
      <ChevronRight size={20} />
    </button>
  {/if}

  <div
    class="absolute bottom-3 left-1/2 flex -translate-x-1/2 items-center gap-1 rounded-full border border-line bg-glass px-2 py-1 text-ink shadow-panel backdrop-blur-md"
  >
    {#if totalCount > 1}
      <span class="px-1.5 font-mono text-[11px] text-ink-secondary tabular-nums">
        {photoIndex + 1} / {totalCount}
      </span>
      <span class="h-4 w-px bg-line-subtle" aria-hidden="true"></span>
    {/if}

    <button
      type="button"
      onclick={zoomOut}
      disabled={!isZoomed}
      title="Oddal (-)"
      aria-label="Oddal zdjęcie"
      class="flex h-7 w-7 items-center justify-center rounded-full text-ink-secondary transition-colors hover:bg-elevated hover:text-ink disabled:opacity-35 cursor-pointer disabled:cursor-default"
    >
      <ZoomOut size={14} />
    </button>

    <button
      type="button"
      onclick={resetZoom}
      disabled={!isZoomed}
      title="Resetuj powiększenie (0)"
      aria-label="Resetuj powiększenie"
      class="min-w-11 rounded-full px-1.5 py-0.5 text-center font-mono text-[11px] tabular-nums transition-colors hover:bg-elevated disabled:hover:bg-transparent cursor-pointer disabled:cursor-default"
    >
      {zoomPercent}%
    </button>

    <button
      type="button"
      onclick={zoomIn}
      disabled={scale >= MAX_SCALE - 0.01}
      title="Przybliż (+)"
      aria-label="Przybliż zdjęcie"
      class="flex h-7 w-7 items-center justify-center rounded-full text-ink-secondary transition-colors hover:bg-elevated hover:text-ink disabled:opacity-35 cursor-pointer disabled:cursor-default"
    >
      <ZoomIn size={14} />
    </button>

    <span class="h-4 w-px bg-line-subtle" aria-hidden="true"></span>

    <button
      type="button"
      onclick={onToggleInfoPanel}
      title={showInfoPanel ? "Ukryj panel informacji (I)" : "Pokaż panel informacji (I)"}
      aria-label={showInfoPanel ? "Ukryj panel informacji" : "Pokaż panel informacji"}
      class="flex h-7 w-7 items-center justify-center rounded-full text-ink-secondary transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
    >
      {#if showInfoPanel}
        <PanelRightClose size={14} />
      {:else}
        <PanelRightOpen size={14} />
      {/if}
    </button>

    <button
      type="button"
      onclick={onToggleFullscreen}
      title={isFullscreen ? "Wyjdź z pełnego ekranu (F)" : "Pełny ekran (F)"}
      aria-label={isFullscreen ? "Wyjdź z pełnego ekranu" : "Pełny ekran"}
      class="flex h-7 w-7 items-center justify-center rounded-full text-ink-secondary transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
    >
      {#if isFullscreen}
        <Minimize2 size={14} />
      {:else}
        <Maximize2 size={14} />
      {/if}
    </button>
  </div>
</div>
