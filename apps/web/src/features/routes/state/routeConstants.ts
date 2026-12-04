export const ROUTE_COLORS = [
  { label: "Neonowy róż (Hot Pink)", value: "#ff00aa" },
  { label: "Radioaktywna limonka", value: "#39ff14" },
  { label: "Neonowy cyjan", value: "#00f5ff" },
  { label: "Wściekły pomarańcz", value: "#ff5500" },
  { label: "Laserowy żółty", value: "#ffee00" },
  { label: "Elektryczny fiolet", value: "#aa00ff" },
  { label: "Krwiście czerwony", value: "#ff0033" },
] as const;

export type RouteColor = (typeof ROUTE_COLORS)[number]["value"];

export const SUGGESTED_ROUTE_TAGS = [
  "Tatry",
  "Beskidy",
  "Bieszczady",
  "Sudety",
  "KGP",
  "Zima",
] as const;

export type PrintStatusFilter = "all" | "planned" | "printed" | "unprinted";
export type RouteOwnershipFilter = "all" | "mine" | "shared";
