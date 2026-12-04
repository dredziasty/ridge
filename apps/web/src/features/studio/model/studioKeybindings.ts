import type { CameraPreset } from "../engine/scene";

export interface StudioKeybindingHandlers {
  undo: () => void;
  redo: () => void;
  cancelEscape: () => void;
  selectViewPreset: (preset: CameraPreset) => void;
  toggleProjection: () => void;
  toggleMeasureMode: () => void;
  toggleDimensions: () => void;
  toggleClipQuick: () => void;
}

export function createStudioKeyDownHandler(
  handlers: StudioKeybindingHandlers,
): (e: KeyboardEvent) => void {
  return (e: KeyboardEvent) => {
    if (document.querySelector("dialog[open]")) return;
    const target = e.target as HTMLElement | null;
    const isTyping =
      target?.tagName === "INPUT" ||
      target?.tagName === "TEXTAREA" ||
      target?.tagName === "SELECT" ||
      Boolean(target?.isContentEditable);

    const k = e.key.toLowerCase();

    if ((e.ctrlKey || e.metaKey) && !e.altKey) {
      if (isTyping) return;
      if (k === "z") {
        e.preventDefault();
        if (e.shiftKey) {
          handlers.redo();
        } else {
          handlers.undo();
        }
        return;
      }
      if (k === "y") {
        e.preventDefault();
        handlers.redo();
        return;
      }
      return;
    }

    if (isTyping || e.altKey) return;

    if (k === "escape") {
      handlers.cancelEscape();
    } else if (k === "0") {
      handlers.selectViewPreset("iso");
    } else if (k === "1") {
      handlers.selectViewPreset("top");
    } else if (k === "2") {
      handlers.selectViewPreset("bottom");
    } else if (k === "3") {
      handlers.selectViewPreset("front");
    } else if (k === "4") {
      handlers.selectViewPreset("side");
    } else if (k === "o") {
      handlers.toggleProjection();
    } else if (k === "m") {
      handlers.toggleMeasureMode();
    } else if (k === "d") {
      handlers.toggleDimensions();
    } else if (k === "c") {
      handlers.toggleClipQuick();
    }
  };
}
