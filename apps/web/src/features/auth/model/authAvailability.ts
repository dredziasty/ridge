interface HttpStatusLike {
  status?: unknown;
}

/**
 * Returns `true` when an auth bootstrap error indicates that `/api/auth/*`
 * routes are intentionally disabled at the reverse proxy (e.g. demo-only
 * deployments returning HTTP 404 or 405).
 */
export function isAuthEndpointDisabledError(err: unknown): boolean {
  if (typeof err !== "object" || err === null) return false;
  const status = (err as HttpStatusLike).status;
  return status === 404 || status === 405;
}
