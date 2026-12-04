import type { StudioConfig } from "../model/studioTypes";

const MAX_HISTORY_STEPS = 30;

export class StudioHistory {
  private undoStack = $state<string[]>([]);
  private redoStack = $state<string[]>([]);
  private currentJson: string | null = null;

  canUndo = $derived(this.undoStack.length > 0);
  canRedo = $derived(this.redoStack.length > 0);

  reset(initial: StudioConfig) {
    this.undoStack = [];
    this.redoStack = [];
    this.currentJson = JSON.stringify(initial);
  }

  commit(snapshot: StudioConfig) {
    const serialized = JSON.stringify(snapshot);
    if (this.currentJson === null) {
      this.currentJson = serialized;
      return;
    }
    if (serialized === this.currentJson) {
      return;
    }
    const nextUndo = [...this.undoStack, this.currentJson];
    if (nextUndo.length > MAX_HISTORY_STEPS) {
      nextUndo.splice(0, nextUndo.length - MAX_HISTORY_STEPS);
    }
    this.undoStack = nextUndo;
    this.currentJson = serialized;
    this.redoStack = [];
  }

  undo(): StudioConfig | null {
    if (this.undoStack.length === 0 || this.currentJson === null) {
      return null;
    }
    const prevJson = this.undoStack[this.undoStack.length - 1];
    this.undoStack = this.undoStack.slice(0, -1);
    const nextRedo = [...this.redoStack, this.currentJson];
    if (nextRedo.length > MAX_HISTORY_STEPS) {
      nextRedo.splice(0, nextRedo.length - MAX_HISTORY_STEPS);
    }
    this.redoStack = nextRedo;
    this.currentJson = prevJson;
    return JSON.parse(prevJson) as StudioConfig;
  }

  redo(): StudioConfig | null {
    if (this.redoStack.length === 0 || this.currentJson === null) {
      return null;
    }
    const nextJson = this.redoStack[this.redoStack.length - 1];
    this.redoStack = this.redoStack.slice(0, -1);
    const nextUndo = [...this.undoStack, this.currentJson];
    if (nextUndo.length > MAX_HISTORY_STEPS) {
      nextUndo.splice(0, nextUndo.length - MAX_HISTORY_STEPS);
    }
    this.undoStack = nextUndo;
    this.currentJson = nextJson;
    return JSON.parse(nextJson) as StudioConfig;
  }
}
