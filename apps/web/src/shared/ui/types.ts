export type UiTone =
  | "neutral"
  | "accent"
  | "success"
  | "warning"
  | "info"
  | "danger";

export interface SegmentedOption<V extends string> {
  value: V;
  label: string;
  title?: string;
}

export interface ColorSwatchOption {
  value: string;
  label: string;
}
