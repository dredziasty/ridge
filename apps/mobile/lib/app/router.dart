import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/model/auth_models.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/state/auth_controller.dart';
import '../features/map/screens/map_screen.dart';
import '../features/profile/screens/offline_packs_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/recording_settings_screen.dart';
import '../features/profile/screens/sync_queue_screen.dart';
import '../features/routes/screens/route_detail_screen.dart';
import '../features/routes/screens/routes_list_screen.dart';
import '../features/stats/screens/stats_screen.dart';
import 'app_routes.dart';
import 'app_shell.dart';
import 'splash_screen.dart';

export 'app_routes.dart';

/// Pure auth guard redirect logic (unit-tested independently of widget tree).
String? resolveAuthRedirect({
  required AuthStatus status,
  required String location,
}) {
  final onSplash = location == AppRoutes.splash;
  final onLogin = location == AppRoutes.login;

  switch (status) {
    case AuthStatus.initializing:
      return onSplash ? null : AppRoutes.splash;
    case AuthStatus.unauthenticated:
    case AuthStatus.authenticating:
      return onLogin ? null : AppRoutes.login;
    case AuthStatus.authenticated:
      if (onSplash || onLogin) {
        return AppRoutes.map;
      }
      return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (_, _) {
    refreshListenable.value++;
  });
  ref.onDispose(refreshListenable.dispose);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      return resolveAuthRedirect(
        status: authState.status,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) =>
            const SplashScreen(statusText: 'Weryfikowanie sesji…'),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.map,
                builder: (context, state) => const MapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.routes,
                builder: (context, state) => const RoutesListScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) =>
                        RouteDetailScreen(routeId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.stats,
                builder: (context, state) => const StatsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'offline-packs',
                    builder: (context, state) => const OfflinePacksScreen(),
                  ),
                  GoRoute(
                    path: 'sync-queue',
                    builder: (context, state) => const SyncQueueScreen(),
                  ),
                  GoRoute(
                    path: 'recording-settings',
                    builder: (context, state) =>
                        const RecordingSettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
