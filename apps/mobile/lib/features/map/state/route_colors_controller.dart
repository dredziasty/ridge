import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/ui/route_colors.dart';
import '../../auth/api/auth_api.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';

const String _planningColorPrefKey = 'ridge_planning_route_color';
const String _displayColorPrefKey = 'ridge_display_route_color';

/// Immutable route color preferences synced across Ridge Web and Mobile.
@immutable
class RouteColorsState {
  const RouteColorsState({
    this.planningHex = RouteColors.defaultPlanningHex,
    this.displayHex = RouteColors.defaultDisplayHex,
  });

  final String planningHex;
  final String displayHex;

  Color get planningColor => RouteColors.parseColor(
    planningHex,
    fallback: RouteColors.defaultPlanningHex,
  );

  Color get displayColor => RouteColors.parseColor(
    displayHex,
    fallback: RouteColors.defaultDisplayHex,
  );

  RouteColorsState copyWith({String? planningHex, String? displayHex}) {
    return RouteColorsState(
      planningHex: planningHex ?? this.planningHex,
      displayHex: displayHex ?? this.displayHex,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RouteColorsState &&
        other.planningHex == planningHex &&
        other.displayHex == displayHex;
  }

  @override
  int get hashCode => Object.hash(planningHex, displayHex);
}

final routeColorsControllerProvider =
    NotifierProvider<RouteColorsController, RouteColorsState>(
      RouteColorsController.new,
    );

/// Synchronizes user route planning and display colors with `/auth/me/map-settings`
/// while persisting locally in `SharedPreferences` for instant offline availability.
class RouteColorsController extends Notifier<RouteColorsState> {
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  bool _initialized = false;

  @override
  RouteColorsState build() {
    ref.onDispose(() {
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      final prevSettings = prev?.user?.mapSettings;
      final nextSettings = next.user?.mapSettings;
      if (next.status == AuthStatus.authenticated &&
          nextSettings != null &&
          nextSettings != prevSettings) {
        _applyRemoteSettings(nextSettings);
      } else if (next.status == AuthStatus.unauthenticated &&
          prev?.status == AuthStatus.authenticated) {
        state = const RouteColorsState();
      }
    });

    if (!_initialized) {
      _initialized = true;
      _realtimeSub = ref.read(realtimeClientProvider).events.listen((event) {
        if (event is RealtimeUserMapSettingsChangedEvent ||
            event is RealtimeResyncEvent) {
          unawaited(refreshFromServer());
        }
      });
      unawaited(Future.microtask(_hydrateLocal));
    }

    final initialSettings = ref.read(authControllerProvider).user?.mapSettings;
    if (initialSettings != null) {
      return RouteColorsState(
        planningHex: initialSettings.planningRouteColor,
        displayHex: initialSettings.displayRouteColor,
      );
    }
    return const RouteColorsState();
  }

  Future<void> _hydrateLocal() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      if (!ref.mounted) return;
      final savedPlanning = prefs.getString(_planningColorPrefKey);
      final savedDisplay = prefs.getString(_displayColorPrefKey);
      final authSettings = ref.read(authControllerProvider).user?.mapSettings;
      final nextPlanning = RouteColors.sanitizeHex(
        authSettings?.planningRouteColor ?? savedPlanning,
        fallback: RouteColors.defaultPlanningHex,
      );
      final nextDisplay = RouteColors.sanitizeHex(
        authSettings?.displayRouteColor ?? savedDisplay,
        fallback: RouteColors.defaultDisplayHex,
      );
      state = RouteColorsState(
        planningHex: nextPlanning,
        displayHex: nextDisplay,
      );
    } catch (_) {}
  }

  void _applyRemoteSettings(UserMapSettings settings) {
    final next = RouteColorsState(
      planningHex: RouteColors.sanitizeHex(
        settings.planningRouteColor,
        fallback: RouteColors.defaultPlanningHex,
      ),
      displayHex: RouteColors.sanitizeHex(
        settings.displayRouteColor,
        fallback: RouteColors.defaultDisplayHex,
      ),
    );
    if (next == state) return;
    state = next;
    unawaited(_saveLocal(next));
  }

  Future<void> _saveLocal(RouteColorsState value) async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setString(_planningColorPrefKey, value.planningHex);
      await prefs.setString(_displayColorPrefKey, value.displayHex);
    } catch (_) {}
  }

  Future<void> setPlanningColor(String rawHex) async {
    final normalized = RouteColors.sanitizeHex(
      rawHex,
      fallback: RouteColors.defaultPlanningHex,
    );
    if (state.planningHex == normalized) return;
    final next = state.copyWith(planningHex: normalized);
    state = next;
    await _saveLocal(next);
    await _persistToServer(planningRouteColor: normalized);
  }

  Future<void> setDisplayColor(String rawHex) async {
    final normalized = RouteColors.sanitizeHex(
      rawHex,
      fallback: RouteColors.defaultDisplayHex,
    );
    if (state.displayHex == normalized) return;
    final next = state.copyWith(displayHex: normalized);
    state = next;
    await _saveLocal(next);
    await _persistToServer(displayRouteColor: normalized);
  }

  Future<void> refreshFromServer() async {
    if (ref.read(authControllerProvider).status != AuthStatus.authenticated) {
      return;
    }
    try {
      final profile = await ref.read(authApiProvider).fetchCurrentUser();
      if (!ref.mounted) return;
      _applyRemoteSettings(profile.mapSettings);
      await ref
          .read(authControllerProvider.notifier)
          .updateCachedMapSettings(profile.mapSettings);
    } catch (_) {
      // Offline or transient error: keep local preferences intact.
    }
  }

  Future<void> _persistToServer({
    String? planningRouteColor,
    String? displayRouteColor,
  }) async {
    if (ref.read(authControllerProvider).status != AuthStatus.authenticated) {
      return;
    }
    try {
      final updated = await ref
          .read(authApiProvider)
          .patchMapSettings(
            planningRouteColor: planningRouteColor,
            displayRouteColor: displayRouteColor,
          );
      if (!ref.mounted) return;
      await ref
          .read(authControllerProvider.notifier)
          .updateCachedMapSettings(updated);
    } catch (_) {
      // Silent offline fallback: local preference stays active immediately.
    }
  }
}
