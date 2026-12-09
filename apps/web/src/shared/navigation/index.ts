export type AppRoutePath = "/" | "/admin" | "/app" | "/dashboard" | "/studio/:id";

export interface NavigateOptions {
  params?: Record<string, string>;
  replace?: boolean;
}

export interface NavigationAdapter {
  navigate: (path: AppRoutePath, options?: NavigateOptions) => void | Promise<void>;
  preload: (path: AppRoutePath) => void | Promise<void>;
  getParam: (key: string) => string | undefined;
}

let adapter: NavigationAdapter | null = null;

export function registerNavigation(next: NavigationAdapter): void {
  adapter = next;
}

export function navigateTo(
  path: AppRoutePath,
  options?: NavigateOptions,
): void | Promise<void> {
  if (!adapter) {
    throw new Error("Navigation adapter has not been registered yet");
  }
  return adapter.navigate(path, options);
}

export function preloadRoute(path: AppRoutePath): void | Promise<void> {
  return adapter?.preload(path);
}

export function getRouteParam(key: string): string | undefined {
  return adapter?.getParam(key);
}
