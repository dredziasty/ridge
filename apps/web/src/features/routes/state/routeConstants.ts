export {
  DEFAULT_DISPLAY_ROUTE_COLOR,
  DEFAULT_PLANNING_ROUTE_COLOR,
  ROUTE_COLORS,
  type RouteColor,
} from "@/shared/geo/routeColors";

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
