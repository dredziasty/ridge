<script lang="ts">
  import QRCode from "qrcode";

  interface Props {
    value: string;
    size?: number;
    label?: string;
  }

  let { value, size = 180, label = "Kod QR" }: Props = $props();

  let matrix = $derived.by(() => {
    const trimmed = value.trim();
    if (!trimmed) return null;
    try {
      const qr = QRCode.create(trimmed, { errorCorrectionLevel: "M" });
      const count = qr.modules.size;
      const paths: string[] = [];
      for (let y = 0; y < count; y += 1) {
        for (let x = 0; x < count; x += 1) {
          if (qr.modules.get(y, x)) {
            paths.push(`M${x},${y}h1v1h-1z`);
          }
        }
      }
      return { count, pathData: paths.join("") };
    } catch {
      return null;
    }
  });

  const quietZone = 3;
</script>

{#if matrix}
  {@const viewSize = matrix.count + quietZone * 2}
  <div
    class="inline-flex items-center justify-center rounded-md border border-line bg-white p-2.5 shadow-sm"
    style={`width: ${size}px; height: ${size}px;`}
  >
    <svg
      role="img"
      aria-label={label}
      viewBox={`-${quietZone} -${quietZone} ${viewSize} ${viewSize}`}
      shape-rendering="crispEdges"
      class="h-full w-full"
    >
      <rect
        x={-quietZone}
        y={-quietZone}
        width={viewSize}
        height={viewSize}
        fill="#FFFFFF"
      />
      <path d={matrix.pathData} fill="#0D1014" />
    </svg>
  </div>
{/if}
