import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/map/screens/map_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/routes/screens/routes_screen.dart';
import '../features/stats/screens/stats_screen.dart';
import 'app_shell.dart';
import 'splash_screen.dart';
import 'theme_mode_provider.dart';

abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String map = '/map';
  static const String routes = '/routes';
  static const String stats = '/stats';
  static const String profile = '/profile';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ValueNotifier<int>(0);
  ref.listen<AsyncValue<bool>>(appBootstrapProvider, (_, _) {
    refreshListenable.value++;
  });
  ref.onDispose(refreshListenable.dispose);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final boot = ref.read(appBootstrapProvider);
      final onSplash = state.matchedLocation == AppRoutes.splash;
      if (!boot.hasValue) {
        return onSplash ? null : AppRoutes.splash;
      }
      if (onSplash) {
        return AppRoutes.map;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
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
                builder: (context, state) => const RoutesScreen(),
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
