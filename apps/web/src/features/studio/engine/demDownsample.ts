import type { RouteDemData } from "../model/studioTypes";

/**
 * Downsamples a preview DEM grid by ~2x for responsive draft previews during slider drags.
 */
export function downsampleDem(src: RouteDemData): RouteDemData {
  if (Math.max(src.cols, src.rows) <= 115) return src;

  const cols = Math.max(48, Math.round(src.cols * 0.5));
  const rows = Math.max(48, Math.round(src.rows * 0.5));
  const elevationsM = new Float32Array(cols * rows);

  for (let r = 0; r < rows; r++) {
    const sy = (r / (rows - 1)) * (src.rows - 1);
    const y0 = Math.floor(sy);
    const y1 = Math.min(y0 + 1, src.rows - 1);
    const fy = sy - y0;
    for (let c = 0; c < cols; c++) {
      const sx = (c / (cols - 1)) * (src.cols - 1);
      const x0 = Math.floor(sx);
      const x1 = Math.min(x0 + 1, src.cols - 1);
      const fx = sx - x0;

      const h00 = src.elevationsM[y0 * src.cols + x0];
      const h10 = src.elevationsM[y0 * src.cols + x1];
      const h01 = src.elevationsM[y1 * src.cols + x0];
      const h11 = src.elevationsM[y1 * src.cols + x1];
      const top = h00 + (h10 - h00) * fx;
      const bot = h01 + (h11 - h01) * fx;
      elevationsM[r * cols + c] = top + (bot - top) * fy;
    }
  }

  let waterMask: Uint8Array | null = null;
  if (src.waterMask) {
    const sc = src.cols - 1;
    const sr = src.rows - 1;
    const dc = cols - 1;
    const dr = rows - 1;
    waterMask = new Uint8Array(dc * dr);
    for (let r = 0; r < dr; r++) {
      const sy = Math.min(sr - 1, Math.round(((r + 0.5) / dr) * sr - 0.5));
      for (let c = 0; c < dc; c++) {
        const sx = Math.min(sc - 1, Math.round(((c + 0.5) / dc) * sc - 0.5));
        waterMask[r * dc + c] = src.waterMask[sy * sc + sx];
      }
    }
  }

  return {
    cols,
    rows,
    widthM: src.widthM,
    depthM: src.depthM,
    elevationsM,
    routeXyM: src.routeXyM,
    waterMask,
    demSourceUsed: src.demSourceUsed,
  };
}
