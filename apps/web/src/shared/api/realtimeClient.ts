import { API_URL } from "./apiClient";

export interface RealtimeFrame {
  type: string;
  [key: string]: unknown;
}

type RealtimeListener = (frame: RealtimeFrame) => void;

const listeners = new Set<RealtimeListener>();
let socket: WebSocket | null = null;
let shouldBeConnected = false;
let reconnectTimer: ReturnType<typeof setTimeout> | null = null;
let reconnectDelayMs = 1000;
let hasConnectedOnce = false;

const MAX_RECONNECT_DELAY_MS = 15_000;

function buildWsUrl(): string {
  const base = API_URL.replace(/\/+$/, "");
  if (base.startsWith("https://")) {
    return `wss://${base.slice("https://".length)}/ws`;
  }
  if (base.startsWith("http://")) {
    return `ws://${base.slice("http://".length)}/ws`;
  }
  const proto = window.location.protocol === "https:" ? "wss:" : "ws:";
  const prefix = base.startsWith("/") ? base : `/${base}`;
  return `${proto}//${window.location.host}${prefix}/ws`;
}

function emit(frame: RealtimeFrame) {
  for (const listener of listeners) {
    try {
      listener(frame);
    } catch (err) {
      console.error("Realtime listener error:", err);
    }
  }
}

function scheduleReconnect() {
  if (!shouldBeConnected || reconnectTimer !== null) return;
  const delay = reconnectDelayMs;
  reconnectDelayMs = Math.min(reconnectDelayMs * 2, MAX_RECONNECT_DELAY_MS);
  reconnectTimer = setTimeout(() => {
    reconnectTimer = null;
    if (shouldBeConnected) openSocket();
  }, delay);
}

function openSocket() {
  if (typeof window === "undefined" || !shouldBeConnected) return;
  if (
    socket &&
    (socket.readyState === WebSocket.OPEN ||
      socket.readyState === WebSocket.CONNECTING)
  ) {
    return;
  }

  let ws: WebSocket;
  try {
    ws = new WebSocket(buildWsUrl());
  } catch {
    scheduleReconnect();
    return;
  }

  socket = ws;

  ws.addEventListener("open", () => {
    const isReconnect = hasConnectedOnce;
    hasConnectedOnce = true;
    reconnectDelayMs = 1000;
    if (isReconnect) {
      emit({ type: "reconnected" });
    }
  });

  ws.addEventListener("message", (event) => {
    if (typeof event.data !== "string") return;
    try {
      const parsed = JSON.parse(event.data) as RealtimeFrame;
      if (parsed && typeof parsed.type === "string") {
        emit(parsed);
      }
    } catch {
      // Ignore malformed frames
    }
  });

  ws.addEventListener("close", () => {
    if (socket === ws) {
      socket = null;
    }
    if (shouldBeConnected) {
      scheduleReconnect();
    }
  });

  ws.addEventListener("error", () => {
    // `close` event follows and handles reconnect scheduling.
  });
}

export function connectRealtime() {
  if (shouldBeConnected) return;
  shouldBeConnected = true;
  reconnectDelayMs = 1000;
  openSocket();
}

export function disconnectRealtime() {
  shouldBeConnected = false;
  hasConnectedOnce = false;
  if (reconnectTimer !== null) {
    clearTimeout(reconnectTimer);
    reconnectTimer = null;
  }
  if (socket) {
    const current = socket;
    socket = null;
    current.close();
  }
}

export function subscribeRealtime(listener: RealtimeListener): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}
