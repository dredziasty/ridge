import {
  injectTraceHeaders,
  normalizeApiPath,
  withSpan,
} from "@/shared/telemetry/hooks";

export const API_URL =
  import.meta.env.VITE_ROUTING_API_URL ?? "http://127.0.0.1:3001";

function createClientId(): string {
  if (typeof crypto !== "undefined" && typeof crypto.randomUUID === "function") {
    return crypto.randomUUID();
  }
  return `c_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 12)}`;
}

/** Ephemeral per-tab identifier sent via `X-Ridge-Client-Id` and `?client_id=` to suppress self-echoes. */
export const CLIENT_ID = createClientId();

/** Must stay in sync with `CACHE_NAME` in `public/sw.js`. */
export const TILE_SW_CACHE_NAME = "ridge-tiles-v2";
export const LEGACY_TILE_SW_CACHE_NAMES = ["ridge-tiles-v1"] as const;

export class ApiError extends Error {
  readonly status: number;
  readonly code: string | null;

  constructor(status: number, message: string, code: string | null = null) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
  }
}

type UnauthorizedHandler = () => void;

let unauthorizedHandler: UnauthorizedHandler | null = null;

export function registerUnauthorizedHandler(
  handler: UnauthorizedHandler | null,
) {
  unauthorizedHandler = handler;
}

export async function apiFetch(
  path: string,
  init: RequestInit = {},
): Promise<Response> {
  const isAbsolute =
    path.startsWith("http://") || path.startsWith("https://");
  const url = isAbsolute
    ? path
    : `${API_URL}${path.startsWith("/") ? path : `/${path}`}`;

  const headers = new Headers(init.headers);
  if (!headers.has("X-Requested-With")) {
    headers.set("X-Requested-With", "ridge");
  }
  if (!headers.has("X-Ridge-Client-Id")) {
    headers.set("X-Ridge-Client-Id", CLIENT_ID);
  }

  const normalizedPath = isAbsolute ? null : normalizeApiPath(path);
  const shouldTrace =
    normalizedPath !== null &&
    !normalizedPath.startsWith("/telemetry/") &&
    !normalizedPath.startsWith("/tiles");

  const execute = async () => {
    const res = await fetch(url, {
      ...init,
      headers,
      credentials: "include",
    });

    if (
      res.status === 401 &&
      !path.startsWith("/auth/") &&
      !path.startsWith("/demo/")
    ) {
      unauthorizedHandler?.();
    }

    return res;
  };

  if (!shouldTrace) {
    return execute();
  }

  const method = (init.method ?? "GET").toUpperCase();
  return withSpan(
    `HTTP ${method} ${normalizedPath}`,
    {
      "http.request.method": method,
      "url.path": normalizedPath,
    },
    async (span) => {
      injectTraceHeaders(headers);
      const res = await execute();
      span.setAttribute("http.response.status_code", res.status);
      if (res.status >= 500) {
        span.recordError(new Error(`HTTP ${res.status} ${method} ${normalizedPath}`));
      }
      return res;
    },
  );
}

export async function readApiErrorInfo(
  res: Response,
): Promise<{ message: string; code: string | null }> {
  const text = (await res.text().catch(() => "")).trim();
  if (!text) return { message: `HTTP ${res.status}`, code: null };
  try {
    const parsed = JSON.parse(text) as {
      error?: string;
      message?: string;
      code?: string;
    };
    return {
      message: parsed.error ?? parsed.message ?? text,
      code: typeof parsed.code === "string" ? parsed.code : null,
    };
  } catch {
    return { message: text, code: null };
  }
}

export async function readApiError(res: Response): Promise<string> {
  return (await readApiErrorInfo(res)).message;
}

export async function assertApiOk(res: Response): Promise<Response> {
  if (!res.ok) {
    const { message, code } = await readApiErrorInfo(res);
    throw new ApiError(res.status, message, code);
  }
  return res;
}

export async function apiJson<T>(
  path: string,
  init: RequestInit = {},
): Promise<T> {
  const res = await assertApiOk(await apiFetch(path, init));
  return (await res.json()) as T;
}
