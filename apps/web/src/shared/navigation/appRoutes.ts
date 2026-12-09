export function isKnownAppRoute(pathname: string): boolean {
  const normalized =
    pathname.length > 1 && pathname.endsWith("/")
      ? pathname.slice(0, -1)
      : pathname;
  const lower = normalized.toLowerCase();
  return (
    lower === "/" ||
    lower === "/admin" ||
    lower === "/app" ||
    lower === "/dashboard" ||
    /^\/studio\/[^/]+$/.test(lower)
  );
}
