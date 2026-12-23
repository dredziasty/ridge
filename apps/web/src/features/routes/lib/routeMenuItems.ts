import {
  Copy,
  Download,
  Pencil,
  PenLine,
  Share2,
  Trash2,
  X,
} from "@lucide/svelte";
import type { ActionMenuItem } from "@/shared/ui";
import type { RouteSummary } from "../api/routesApi";

export interface RouteMenuHandlers {
  demoMode?: boolean;
  isEditingActive?: boolean;
  copying?: boolean;
  onEdit: () => void;
  onOpenDetails: () => void;
  onOpenShare: () => void;
  onExportGpx: () => void;
  onRequestDelete: () => void;
  onCopyRoute: () => void;
  onRequestLeave: () => void;
}

export function buildRouteMenuItems(
  item: RouteSummary,
  handlers: RouteMenuHandlers,
): ActionMenuItem[] {
  const items: ActionMenuItem[] = [];

  if (handlers.demoMode) {
    if (item.access_role !== "viewer") {
      items.push({
        id: "edit",
        label: handlers.isEditingActive
          ? "Edycja przebiegu (aktywna)"
          : "Edytuj przebieg",
        icon: PenLine,
        tone: handlers.isEditingActive ? "accent" : "default",
        onclick: handlers.onEdit,
      });
    }
    items.push({
      id: "gpx",
      label: "Eksportuj GPX",
      icon: Download,
      onclick: handlers.onExportGpx,
    });
    if (item.access_role === "owner") {
      items.push({
        id: "delete",
        label: "Usuń trasę",
        icon: Trash2,
        tone: "danger",
        separatorBefore: true,
        onclick: handlers.onRequestDelete,
      });
    }
    return items;
  }

  if (item.access_role !== "viewer") {
    items.push({
      id: "edit",
      label: handlers.isEditingActive
        ? "Edycja przebiegu (aktywna)"
        : "Edytuj przebieg",
      icon: PenLine,
      tone: handlers.isEditingActive ? "accent" : "default",
      onclick: handlers.onEdit,
    });
  }

  items.push({
    id: "details",
    label: "Szczegóły i wydruki",
    icon: Pencil,
    onclick: handlers.onOpenDetails,
  });

  if (item.access_role === "owner") {
    items.push({
      id: "share",
      label: "Udostępnij",
      icon: Share2,
      badge:
        item.shared_with_count > 0 ? String(item.shared_with_count) : undefined,
      tone: item.shared_with_count > 0 ? "accent" : "default",
      onclick: handlers.onOpenShare,
    });
  }

  items.push({
    id: "gpx",
    label: "Eksportuj GPX",
    icon: Download,
    onclick: handlers.onExportGpx,
  });

  if (item.access_role === "owner") {
    items.push({
      id: "delete",
      label: "Usuń trasę",
      icon: Trash2,
      tone: "danger",
      separatorBefore: true,
      onclick: handlers.onRequestDelete,
    });
  } else {
    items.push({
      id: "copy",
      label: "Kopiuj trasę",
      icon: Copy,
      disabled: Boolean(handlers.copying),
      separatorBefore: true,
      onclick: handlers.onCopyRoute,
    });
    items.push({
      id: "leave",
      label: "Opuść trasę",
      icon: X,
      tone: "danger",
      onclick: handlers.onRequestLeave,
    });
  }

  return items;
}
