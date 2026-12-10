import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/app/router.dart';
import 'package:ridge_mobile/features/auth/api/auth_api.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/platform/secure_token_store.dart';
import 'package:ridge_mobile/shared/platform/sso_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryTokenStore implements TokenStore {
  StoredSession? session;

  @override
  Future<void> clearSession() async => session = null;

  @override
  Future<StoredSession?> readSession() async => session;

  @override
  Future<void> saveSession({
    required String token,
    required DateTime expiresAt,
    required String cachedUserJson,
  }) async {
    session = StoredSession(
      token: token,
      expiresAt: expiresAt,
      cachedUserJson: cachedUserJson,
    );
  }

  @override
  Future<void> updateCachedUserJson(String cachedUserJson) async {
    final current = session;
    if (current != null) {
      session = StoredSession(
        token: current.token,
        expiresAt: current.expiresAt,
        cachedUserJson: cachedUserJson,
      );
    }
  }
}

class _InMemoryServerConfigStore implements ServerConfigStore {
  _InMemoryServerConfigStore([this.config]);

  ServerConfig? config;

  @override
  Future<void> clear() async => config = null;

  @override
  Future<ServerConfig?> load() async => config;

  @override
  Future<void> save(ServerConfig value) async => config = value;
}

class _FakeSsoLauncher implements SsoLauncher {
  _FakeSsoLauncher(this.handler);

  final Future<Uri> Function(Uri url, String scheme) handler;

  @override
  Future<Uri> authenticate({
    required Uri authorizationUrl,
    required String callbackScheme,
  }) {
    return handler(authorizationUrl, callbackScheme);
  }
}

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi({
    this.healthResult,
    this.currentUserHandler,
    this.exchangeHandler,
  }) : logoutHandler = null,
       super(
         client: RidgeApiClient(readBaseUrl: () => null, readToken: () => null),
         healthProber: (_) async =>
             healthResult ??
             ServerHealthResult.ok(
               const ServerConfig(
                 displayUrl: 'https://ridge.example.com',
                 apiBaseUrl: 'https://ridge.example.com/api',
               ),
             ),
       );

  final ServerHealthResult? healthResult;
  final Future<UserProfile> Function()? currentUserHandler;
  final Future<AuthSession> Function(String code, String verifier)?
  exchangeHandler;
  final Future<LogoutResponseDto> Function()? logoutHandler;

  int logoutCalls = 0;

  @override
  Future<UserProfile> fetchCurrentUser() {
    if (currentUserHandler != null) return currentUserHandler!();
    throw const NetworkApiError(message: 'offline');
  }

  @override
  Future<AuthSession> exchangeMobileCode({
    required String apiBaseUrl,
    required String code,
    required String codeVerifier,
    required String deviceName,
  }) {
    if (exchangeHandler != null) return exchangeHandler!(code, codeVerifier);
    throw const UnauthorizedApiError(message: 'not stubbed');
  }

  @override
  Future<LogoutResponseDto> logout() async {
    logoutCalls++;
    if (logoutHandler != null) return logoutHandler!();
    return const LogoutResponseDto(ok: true);
  }
}

const _sampleConfig = ServerConfig(
  displayUrl: 'https://ridge.example.com',
  apiBaseUrl: 'https://ridge.example.com/api',
);

const _sampleUser = UserProfile(
  id: 'user-1',
  username: 'kamil',
  displayName: 'Kamil Góral',
  role: UserRole.admin,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('resolveAuthRedirect matrix', () {
    test('redirects initializing to splash', () {
      expect(
        resolveAuthRedirect(
          status: AuthStatus.initializing,
          location: AppRoutes.map,
        ),
        AppRoutes.splash,
      );
      expect(
        resolveAuthRedirect(
          status: AuthStatus.initializing,
          location: AppRoutes.splash,
        ),
        isNull,
      );
    });

    test('redirects unauthenticated and authenticating to login', () {
      for (final status in [
        AuthStatus.unauthenticated,
        AuthStatus.authenticating,
      ]) {
        expect(
          resolveAuthRedirect(status: status, location: AppRoutes.splash),
          AppRoutes.login,
        );
        expect(
          resolveAuthRedirect(status: status, location: AppRoutes.map),
          AppRoutes.login,
        );
        expect(
          resolveAuthRedirect(status: status, location: AppRoutes.login),
          isNull,
        );
      }
    });

    test(
      'redirects authenticated out of splash/login to map and keeps shell routes',
      () {
        expect(
          resolveAuthRedirect(
            status: AuthStatus.authenticated,
            location: AppRoutes.splash,
          ),
          AppRoutes.map,
        );
        expect(
          resolveAuthRedirect(
            status: AuthStatus.authenticated,
            location: AppRoutes.login,
          ),
          AppRoutes.map,
        );
        expect(
          resolveAuthRedirect(
            status: AuthStatus.authenticated,
            location: AppRoutes.profile,
          ),
          isNull,
        );
      },
    );
  });

  group('AuthController lifecycle', () {
    test(
      'keeps cached user authenticated when offline during bootstrap',
      () async {
        final tokenStore = _InMemoryTokenStore()
          ..session = StoredSession(
            token: 'cached_tok',
            expiresAt: DateTime.utc(2027, 1, 1),
            cachedUserJson: _sampleUser.toCacheJson(),
          );
        final configStore = _InMemoryServerConfigStore(_sampleConfig);
        final fakeApi = _FakeAuthApi(
          currentUserHandler: () async =>
              throw const NetworkApiError(message: 'airplane mode'),
        );

        final container = ProviderContainer(
          overrides: [
            tokenStoreProvider.overrideWithValue(tokenStore),
            serverConfigStoreProvider.overrideWithValue(configStore),
            authApiProvider.overrideWithValue(fakeApi),
          ],
        );
        addTearDown(container.dispose);

        container.read(authControllerProvider);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final state = container.read(authControllerProvider);
        expect(state.status, AuthStatus.authenticated);
        expect(state.connectionMode, ConnectionMode.offlineCached);
        expect(state.user, _sampleUser);
        expect(tokenStore.session?.token, 'cached_tok');
      },
    );

    test(
      'clears stored token and routes unauthenticated on 401 during bootstrap',
      () async {
        final tokenStore = _InMemoryTokenStore()
          ..session = StoredSession(
            token: 'revoked_tok',
            expiresAt: DateTime.utc(2027, 1, 1),
            cachedUserJson: _sampleUser.toCacheJson(),
          );
        final configStore = _InMemoryServerConfigStore(_sampleConfig);
        final fakeApi = _FakeAuthApi(
          currentUserHandler: () async =>
              throw const UnauthorizedApiError(message: 'revoked'),
        );

        final container = ProviderContainer(
          overrides: [
            tokenStoreProvider.overrideWithValue(tokenStore),
            serverConfigStoreProvider.overrideWithValue(configStore),
            authApiProvider.overrideWithValue(fakeApi),
          ],
        );
        addTearDown(container.dispose);

        container.read(authControllerProvider);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final state = container.read(authControllerProvider);
        expect(state.status, AuthStatus.unauthenticated);
        expect(state.errorMessage, isNotNull);
        expect(tokenStore.session, isNull);
      },
    );

    test('completes full PKCE SSO login round-trip and clean logout', () async {
      final tokenStore = _InMemoryTokenStore();
      final configStore = _InMemoryServerConfigStore();
      Uri? launchedUri;
      String? exchangedVerifier;

      final fakeApi = _FakeAuthApi(
        healthResult: ServerHealthResult.ok(_sampleConfig),
        exchangeHandler: (code, verifier) async {
          expect(code, 'one_time_code_abc');
          exchangedVerifier = verifier;
          return AuthSession(
            sessionToken: 'fresh_bearer_tok',
            expiresAt: DateTime.utc(2027, 1, 1),
            user: _sampleUser,
          );
        },
      );
      final fakeLauncher = _FakeSsoLauncher((url, scheme) async {
        launchedUri = url;
        expect(scheme, mobileCallbackScheme);
        return Uri.parse('$mobileRedirectUri?code=one_time_code_abc');
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokenStore),
          serverConfigStoreProvider.overrideWithValue(configStore),
          authApiProvider.overrideWithValue(fakeApi),
          ssoLauncherProvider.overrideWithValue(fakeLauncher),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(authControllerProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(authControllerProvider).status,
        AuthStatus.unauthenticated,
      );

      await controller.signInWithSso('https://ridge.example.com');

      expect(launchedUri?.path, '/api/auth/mobile/login');
      expect(launchedUri?.queryParameters['redirect_uri'], mobileRedirectUri);
      expect(launchedUri?.queryParameters['code_challenge']?.length, 43);
      expect(exchangedVerifier?.length, 43);

      final loggedIn = container.read(authControllerProvider);
      expect(loggedIn.status, AuthStatus.authenticated);
      expect(loggedIn.connectionMode, ConnectionMode.online);
      expect(loggedIn.user, _sampleUser);
      expect(tokenStore.session?.token, 'fresh_bearer_tok');
      expect(
        container.read(authSessionContextProvider).bearerToken,
        'fresh_bearer_tok',
      );

      // Logout revokes token cleanly while retaining serverConfig
      await controller.logout();
      expect(fakeApi.logoutCalls, 1);
      expect(tokenStore.session, isNull);
      expect(container.read(authSessionContextProvider).bearerToken, isNull);
      final loggedOut = container.read(authControllerProvider);
      expect(loggedOut.status, AuthStatus.unauthenticated);
      expect(loggedOut.serverConfig, _sampleConfig);
    });

    test(
      'surfaces Polish error when SSO callback returns ?error=access_denied',
      () async {
        final container = ProviderContainer(
          overrides: [
            tokenStoreProvider.overrideWithValue(_InMemoryTokenStore()),
            serverConfigStoreProvider.overrideWithValue(
              _InMemoryServerConfigStore(),
            ),
            authApiProvider.overrideWithValue(
              _FakeAuthApi(healthResult: ServerHealthResult.ok(_sampleConfig)),
            ),
            ssoLauncherProvider.overrideWithValue(
              _FakeSsoLauncher(
                (_, _) async =>
                    Uri.parse('$mobileRedirectUri?error=access_denied'),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(authControllerProvider.notifier);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await controller.signInWithSso('https://ridge.example.com');

        final state = container.read(authControllerProvider);
        expect(state.status, AuthStatus.unauthenticated);
        expect(state.errorMessage, contains('dostępu'));
      },
    );
  });

  group('resolveMobileCallbackScheme', () {
    test(
      'separates release and non-release OIDC schemes with override support',
      () {
        expect(
          resolveMobileCallbackScheme(isRelease: true, overrideScheme: ''),
          'ridge',
        );
        expect(
          resolveMobileCallbackScheme(isRelease: false, overrideScheme: ''),
          'ridge-dev',
        );
        expect(
          resolveMobileCallbackScheme(
            isRelease: false,
            overrideScheme: ' ridge-custom ',
          ),
          'ridge-custom',
        );
        expect(mobileCallbackScheme, 'ridge-dev');
        expect(mobileRedirectUri, 'ridge-dev://auth/callback');
      },
    );
  });

  group('resolveMobileCallbackScheme', () {
    test(
      'separates release and non-release OIDC schemes with override support',
      () {
        expect(
          resolveMobileCallbackScheme(isRelease: true, overrideScheme: ''),
          'ridge',
        );
        expect(
          resolveMobileCallbackScheme(isRelease: false, overrideScheme: ''),
          'ridge-dev',
        );
        expect(
          resolveMobileCallbackScheme(
            isRelease: false,
            overrideScheme: ' ridge-custom ',
          ),
          'ridge-custom',
        );
        expect(mobileCallbackScheme, 'ridge-dev');
        expect(mobileRedirectUri, 'ridge-dev://auth/callback');
      },
    );
  });
}
