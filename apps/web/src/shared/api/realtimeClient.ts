import { API_URL, CLIENT_ID } from "./apiClient";

export interface RealtimeFrame {
  type: string;
  [key: string]: unknown;
}

type RealtimeListener = (frame: RealtimeFrame) => void;

const listeners = new Set<RealtimeListener>();
let socket: WebSocket | null = null;
let shouldBeConnected = false;
let reconnectTimer: ReturnType<typeof setTimeout> | null = null;
let pongTimer: ReturnType<typeof setTimeout> | null = null;
let reconnectDelayMs = 1000;
let hasConnectedOnce = false;
let hiddenAt: number | null = null;
let lifecycleBound = false;

const MAX_RECONNECT_DELAY_MS = 15_000;
const VISIBILITY_PROBE_MIN_HIDDEN_MS = 15_000;
const PONG_TIMEOUT_MS = 4_000;
const PING_FRAME = JSON.stringify({ type: "ping" });

function buildWsUrl(): string {
  const base = API_URL.replace(/\/+$/, "");
  const query = `client_id=${encodeURIComponent(CLIENT_ID)}`;
  if (base.startsWith("https://")) {
    return `wss://${base.slice("https://".length)}/ws?${query}`;
  }
  if (base.startsWith("http://")) {
    return `ws://${base.slice("http://".length)}/ws?${query}`;
  }
  const proto = window.location.protocol === "https:" ? "wss:" : "ws:";
  const prefix = base.startsWith("/") ? base : `/${base}`;
  return `${proto}//${window.location.host}${prefix}/ws?${query}`;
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

function clearPongTimer() {
  if (pongTimer !== null) {
    clearTimeout(pongTimer);
    pongTimer = null;
  }
}

function clearReconnectTimer() {
  if (reconnectTimer !== null) {
    clearTimeout(reconnectTimer);
    reconnectTimer = null;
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

function probeSocketLiveness() {
  if (!shouldBeConnected) return;
  if (!socket || socket.readyState === WebSocket.CLOSED || socket.readyState === WebSocket.CLOSING) {
    clearReconnectTimer();
    reconnectDelayMs = 1000;
    openSocket();
    return;
  }
  if (socket.readyState !== WebSocket.OPEN) return;

  const activeWs = socket;
  clearPongTimer();
  try {
    activeWs.send(PING_FRAME);
  } catch {
    forceReconnect(activeWs);
    return;
  }

  pongTimer = setTimeout(() => {
    pongTimer = null;
    if (socket === activeWs && shouldBeConnected) {
      forceReconnect(activeWs);
    }
  }, PONG_TIMEOUT_MS);
}

function forceReconnect(staleWs: WebSocket) {
  clearPongTimer();
  if (socket === staleWs) {
    socket = null;
  }
  try {
    staleWs.close();
  } catch {
    // Ignore close errors on dead sockets.
  }
  if (shouldBeConnected) {
    clearReconnectTimer();
    reconnectDelayMs = 1000;
    openSocket();
  }
}

function bindLifecycleListeners() {
  if (lifecycleBound || typeof window === "undefined") return;
  lifecycleBound = true;

  window.addEventListener("online", () => {
    if (!shouldBeConnected) return;
    probeSocketLiveness();
  });

  if (typeof document !== "undefined") {
    document.addEventListener("visibilitychange", () => {
      if (document.visibilityState === "hidden") {
        hiddenAt = Date.now();
        return;
      }
      const awayMs = hiddenAt !== null ? Date.now() - hiddenAt : 0;
      hiddenAt = null;
      if (!shouldBeConnected) return;
      if (!socket || socket.readyState !== WebSocket.OPEN) {
        clearReconnectTimer();
        reconnectDelayMs = 1000;
        openSocket();
      } else if (awayMs >= VISIBILITY_PROBE_MIN_HIDDEN_MS) {
        probeSocketLiveness();
      }
    });
  }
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
    if (socket !== ws) return;
    clearPongTimer();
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
      if (!parsed || typeof parsed.type !== "string") return;
      if (parsed.type === "pong") {
        clearPongTimer();
        return;
      }
      emit(parsed);
    } catch {
      // Ignore malformed frames
    }
  });

  ws.addEventListener("close", () => {
    clearPongTimer();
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
  bindLifecycleListeners();
  if (shouldBeConnected) return;
  shouldBeConnected = true;
  reconnectDelayMs = 1000;
  openSocket();
}

export function disconnectRealtime() {
  shouldBeConnected = false;
  hasConnectedOnce = false;
  hiddenAt = null;
  clearPongTimer();
  clearReconnectTimer();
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
