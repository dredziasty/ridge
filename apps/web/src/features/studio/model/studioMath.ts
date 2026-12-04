export interface FilamentEstimate {
  baseGrams: number;
  insertGrams: number;
  totalGrams: number;
  totalCm3: number;
}

/**
 * Estimates printed PLA filament mass from solid CAD volumes.
 * Base uses ~20% gyroid infill + 3 walls/top/bottom (~0.48 effective solid factor).
 * Thin route insert prints effectively solid (~1.0 factor). PLA density ≈ 1.24 g/cm³.
 */
export function estimatePlaFilament(
  baseVolumeMm3: number,
  insertVolumeMm3: number,
): FilamentEstimate {
  const PLA_DENSITY = 1.24;
  const baseCm3 = Math.max(0, baseVolumeMm3) / 1000;
  const insertCm3 = Math.max(0, insertVolumeMm3) / 1000;
  const baseGrams = baseCm3 * 0.48 * PLA_DENSITY;
  const insertGrams = insertCm3 * 1.0 * PLA_DENSITY;
  return {
    baseGrams,
    insertGrams,
    totalGrams: baseGrams + insertGrams,
    totalCm3: baseCm3 + insertCm3,
  };
}

/**
 * Computes the principal axis angle (PCA) of a route so rotating by this angle
 * aligns the longest span horizontally, minimizing empty corner area on the magnet.
 */
export function computeOptimalRotationDeg(coords: [number, number][]): number {
  if (coords.length < 2) return 0;

  let sumLon = 0;
  let sumLat = 0;
  for (const [lon, lat] of coords) {
    sumLon += lon;
    sumLat += lat;
  }
  const meanLon = sumLon / coords.length;
  const meanLat = sumLat / coords.length;
  const cosLat = Math.cos((meanLat * Math.PI) / 180);

  let sxx = 0;
  let syy = 0;
  let sxy = 0;
  for (const [lon, lat] of coords) {
    const x = (lon - meanLon) * cosLat;
    const y = lat - meanLat;
    sxx += x * x;
    syy += y * y;
    sxy += x * y;
  }

  const angleRad = 0.5 * Math.atan2(2 * sxy, sxx - syy);
  let deg = Math.round((angleRad * 180) / Math.PI);
  if (deg > 90) deg -= 180;
  if (deg < -90) deg += 180;
  return Math.max(-180, Math.min(180, deg));
}
