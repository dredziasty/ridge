import type { DemSourceUsed, RouteDemData } from "../model/studioTypes";

function decodeDemSourceUsed(
  flags: number,
  headerValue: string | null,
): DemSourceUsed {
  const bits = (flags >>> 1) & 0x03;
  if (bits === 1) return "gugik";
  if (bits === 2) return "hybrid";
  if (headerValue === "gugik" || headerValue === "hybrid") return headerValue;
  return "terrarium";
}

/**
 * Decodes the binary DEM payload returned by `GET /routes/:id/dem`.
 */
export function decodeDemBuffer(
  buffer: ArrayBuffer,
  demSourceHeader: string | null,
): RouteDemData {
  if (buffer.byteLength < 32) {
    throw new Error("Nieprawidłowa odpowiedź DEM z serwera");
  }

  const view = new DataView(buffer);
  const cols = view.getUint32(0, true);
  const rows = view.getUint32(4, true);
  const routePoints = view.getUint32(8, true);
  const flags = view.getUint32(12, true);
  const widthM = view.getFloat64(16, true);
  const depthM = view.getFloat64(24, true);

  const elevCount = cols * rows;
  const elevByteLen = elevCount * 4;
  const routeByteLen = routePoints * 8;
  const hasWaterMask = (flags & 1) !== 0;
  const waterByteLen = hasWaterMask ? (cols - 1) * (rows - 1) : 0;

  if (buffer.byteLength < 32 + elevByteLen + routeByteLen + waterByteLen) {
    throw new Error("Niekompletny bufor DEM");
  }

  const waterMask = hasWaterMask
    ? new Uint8Array(buffer, 32 + elevByteLen + routeByteLen, waterByteLen)
    : null;

  return {
    cols,
    rows,
    widthM,
    depthM,
    elevationsM: new Float32Array(buffer, 32, elevCount),
    routeXyM: new Float32Array(buffer, 32 + elevByteLen, routePoints * 2),
    waterMask,
    demSourceUsed: decodeDemSourceUsed(flags, demSourceHeader),
  };
}
