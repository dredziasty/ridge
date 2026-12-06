import type { PresetConfig } from "../../model/presetConfig";

const SHAPE_LABELS: Record<PresetConfig["inlayOptions"]["shape"], string> = {
  rectangle: "Prostokąt",
  rounded_rect: "Zaokrąglony",
  circle: "Koło",
  hexagon: "Heksagon",
};

export function summarizePresetConfig(cfg: PresetConfig): string {
  const parts: string[] = [
    `${cfg.inlayOptions.size_mm} mm`,
    SHAPE_LABELS[cfg.inlayOptions.shape],
  ];
  if (cfg.inlayOptions.keychain_hole_enabled) {
    parts.push("Brelok");
  } else if (cfg.inlayOptions.magnet_enabled) {
    parts.push("Magnes");
  }
  if (cfg.inlayOptions.label.enabled) {
    parts.push("Napis");
  }
  parts.push(cfg.mode === "multicolor" ? "3MF" : "STL");
  return parts.join(" · ");
}

export function presetPreviewSwatches(cfg: PresetConfig): string[] {
  if (cfg.mode === "multicolor") {
    const colors = [cfg.palette.terrain];
    if (cfg.colorOptions.enable_rock) colors.push(cfg.palette.rock);
    if (cfg.colorOptions.enable_water) colors.push(cfg.palette.water);
    colors.push(cfg.insertColor);
    return colors;
  }
  return [cfg.baseColor, cfg.insertColor];
}
