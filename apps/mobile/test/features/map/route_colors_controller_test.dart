import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/api/auth_api.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/state/route_colors_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/realtime_client.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/ui/route_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SpyAuthController extends AuthController {
  _SpyAuthController(this._initial);

  final AuthState _initial;
  UserMapSettings? lastCachedMapSettings;

  @override
  AuthState build() => _initial;

  @override
  Future<void> updateCachedMapSettings(UserMapSettings mapSettings) async {
    lastCachedMapSettings = mapSettings;
    final user = state.user;
    if (user != null) {
      state = state.copyWith(user: user.copyWith(mapSettings: mapSettings));
    }
  }
}

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi({required this.profile})
    : super(
        client: RidgeApiClient(readBaseUrl: () => null, readToken: () => null),
        healthProber: (_) async => ServerHealthResult.ok(
          const ServerConfig(
            displayUrl: 'https://ridge.example',
            apiBaseUrl: 'https://ridge.example/api',
          ),
        ),
      );

  UserProfile profile;
  bool shouldFailPatch = false;
  final List<Map<String, String?>> patchCalls = <Map<String, String?>>[];
  int fetchCalls = 0;

  @override
  Future<UserProfile> fetchCurrentUser() async {
    fetchCalls++;
    return profile;
  }

  @override
  Future<UserMapSettings> patchMapSettings({
    String? planningRouteColor,
    String? displayRouteColor,
  }) async {
    patchCalls.add(<String, String?>{
      'planning': planningRouteColor,
      'display': displayRouteColor,
    });
    if (shouldFailPatch) {
      throw Exception('offline');
    }
    final next = profile.mapSettings.copyWith(
      planningRouteColor: planningRouteColor,
      displayRouteColor: displayRouteColor,
    );
    profile = profile.copyWith(mapSettings: next);
    return next;
  }
}

class _FakeRealtimeClient extends RealtimeClient {
  _FakeRealtimeClient() : super(clientId: 'test-client');

  final StreamController<RealtimeEvent> _controller =
      StreamController<RealtimeEvent>.broadcast();

  @override
  Stream<RealtimeEvent> get events => _controller.stream;

  void emit(RealtimeEvent event) => _controller.add(event);

  @override
  void dispose() {
    unawaited(_controller.close());
    super.dispose();
  }
}

const _baseProfile = UserProfile(
  id: 'u-1',
  username: 'hiker',
  displayName: 'Anna Górska',
  role: UserRole.user,
  mapSettings: UserMapSettings(
    planningRouteColor: '#0ea5e9',
    displayRouteColor: '#14b8a6',
  ),
);

const _authedState = AuthState(
  status: AuthStatus.authenticated,
  user: _baseProfile,
  serverConfig: ServerConfig(
    displayUrl: 'https://ridge.example',
    apiBaseUrl: 'https://ridge.example/api',
  ),
  connectionMode: ConnectionMode.online,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'hydrates from AuthState, persists locally + PATCHes server, and handles offline fallback',
    () async {
      final authCtrl = _SpyAuthController(_authedState);
      final authApi = _FakeAuthApi(profile: _baseProfile);
      final realtime = _FakeRealtimeClient();

      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(() => authCtrl),
          authApiProvider.overrideWithValue(authApi),
          realtimeClientProvider.overrideWithValue(realtime),
        ],
      );
      addTearDown(container.dispose);

      final initial = container.read(routeColorsControllerProvider);
      expect(initial.planningHex, '#0ea5e9');
      expect(initial.displayHex, '#14b8a6');

      final notifier = container.read(routeColorsControllerProvider.notifier);
      await notifier.setPlanningColor('#A855F7');

      final afterPlanning = container.read(routeColorsControllerProvider);
      expect(afterPlanning.planningHex, '#a855f7');
      expect(afterPlanning.displayHex, '#14b8a6');
      expect(authApi.patchCalls.last, const {
        'planning': '#a855f7',
        'display': null,
      });
      expect(authCtrl.lastCachedMapSettings?.planningRouteColor, '#a855f7');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ridge_planning_route_color'), '#a855f7');

      // Offline failure keeps local color active without throwing
      authApi.shouldFailPatch = true;
      await notifier.setDisplayColor('#ef4444');
      expect(
        container.read(routeColorsControllerProvider).displayHex,
        '#ef4444',
      );
      expect(prefs.getString('ridge_display_route_color'), '#ef4444');
    },
  );

  test(
    'refreshes colors when WebSocket emits user_map_settings_changed',
    () async {
      final authCtrl = _SpyAuthController(_authedState);
      final authApi = _FakeAuthApi(profile: _baseProfile);
      final realtime = _FakeRealtimeClient();

      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(() => authCtrl),
          authApiProvider.overrideWithValue(authApi),
          realtimeClientProvider.overrideWithValue(realtime),
        ],
      );
      addTearDown(container.dispose);

      container.read(routeColorsControllerProvider);

      authApi.profile = _baseProfile.copyWith(
        mapSettings: const UserMapSettings(
          planningRouteColor: '#f59e0b',
          displayRouteColor: '#ec4899',
        ),
      );
      realtime.emit(const RealtimeUserMapSettingsChangedEvent());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final synced = container.read(routeColorsControllerProvider);
      expect(authApi.fetchCalls, 1);
      expect(synced.planningHex, '#f59e0b');
      expect(synced.displayHex, '#ec4899');
      expect(
        synced.planningColor,
        RouteColors.parseColor('#f59e0b', fallback: '#ec4899'),
      );
    },
  );
}
