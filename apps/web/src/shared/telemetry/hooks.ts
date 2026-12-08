export type WebRouteBucket = "map" | "studio" | "admin" | "auth" | "other";
export type WebErrorKind = "error" | "unhandledrejection" | "wasm";
export type SpanAttributes = Record<string, string | number | boolean | undefined>;

export interface ActiveSpanHandle {
  setAttribute(key: string, value: string | number | boolean): void;
  recordError(err: unknown): void;
}

export interface TelemetryHooks {
  withSpan<T>(
    name: string,
    attributes: SpanAttributes,
    fn: (span: ActiveSpanHandle) => Promise<T>,
  ): Promise<T>;
  injectTraceHeaders(headers: Headers): void;
  recordClientError(kind: WebErrorKind, err: unknown, context?: string): void;
}

const NOOP_SPAN: ActiveSpanHandle = {
  setAttribute() {},
  recordError() {},
};

let activeHooks: TelemetryHooks | null = null;

export function registerTelemetryHooks(hooks: TelemetryHooks | null): void {
  activeHooks = hooks;
}

export function withSpan<T>(
  name: string,
  attributes: SpanAttributes,
  fn: (span: ActiveSpanHandle) => Promise<T>,
): Promise<T> {
  if (!activeHooks) {
    return fn(NOOP_SPAN);
  }
  return activeHooks.withSpan(name, attributes, fn);
}

export function injectTraceHeaders(headers: Headers): void {
  activeHooks?.injectTraceHeaders(headers);
}

export function recordClientError(
  kind: WebErrorKind,
  err: unknown,
  context?: string,
): void {
  activeHooks?.recordClientError(kind, err, context);
}

export function normalizeRouteBucket(pathname: string): WebRouteBucket {
  const path = pathname.toLowerCase();
  if (path === "/" || path.startsWith("/map")) return "map";
  if (path.includes("/studio")) return "studio";
  if (path.startsWith("/admin")) return "admin";
  if (path.startsWith("/auth") || path.startsWith("/login")) return "auth";
  return "other";
}

export function normalizeApiPath(path: string): string {
  const clean = path.split("?")[0] ?? path;
  return clean
    .replace(
      /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi,
      "{id}",
    )
    .replace(/\/\d+(?=\/|$)/g, "/{n}");
}
