import { createRouter } from "sv-router";
import { isKnownAppRoute } from "@/shared/navigation/appRoutes";
import {
  registerNavigation,
  type AppRoutePath,
} from "@/shared/navigation";
import MapPage from "@/features/map/components/MapPage.svelte";

const { navigate, route, preload } = createRouter({
  "/": MapPage,
  "/dashboard": () =>
    import("@/features/dashboard/components/DashboardPage.svelte"),
  "/app": () =>
    import("@/features/mobile-app/components/MobileAppPage.svelte"),
  "/studio/:id": () =>
    import("@/features/studio/components/StudioPage.svelte"),
  "/admin": () => import("@/features/admin/components/AdminPage.svelte"),
  "*": MapPage,
  hooks: {
    beforeLoad({ pathname }) {
      if (!isKnownAppRoute(pathname)) {
        throw navigate("/", { replace: true });
      }
    },
  },
});

registerNavigation({
  async navigate(path: AppRoutePath, options) {
    if (path === "/studio/:id") {
      const id = options?.params?.id ?? "";
      await navigate("/studio/:id", {
        params: { id },
        replace: options?.replace,
      });
      return;
    }
    await navigate(path, { replace: options?.replace });
  },
  async preload(path: AppRoutePath) {
    await preload(path);
  },
  getParam(key: string) {
    const params = route.params as Record<string, string | undefined>;
    return params[key];
  },
});
