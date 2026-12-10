import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/api/server_config.dart';
import '../../../shared/db/daos/offline_packs_dao.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/platform/map_network_auth.dart';
import '../../../shared/platform/offline_map_adapter.dart';
import '../../../shared/platform/secure_token_store.dart';
import '../../../shared/platform/sso_launcher.dart';
import '../api/auth_api.dart';
import '../model/auth_models.dart';
import '../model/pkce.dart';

final serverConfigStoreProvider = Provider<ServerConfigStore>((ref) {
  return SharedPrefsServerConfigStore(
    ref.watch(sharedPreferencesProvider.future),
  );
});

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  bool _bootstrapStarted = false;

  @override
  AuthState build() {
    ref.read(authSessionContextProvider).onUnauthorized = handleUnauthorized;
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      unawaited(Future.microtask(bootstrap));
    }
    return const AuthState();
  }

  void _setActiveCredentials(String apiBaseUrl, String token) {
    ref.read(authSessionContextProvider)
      ..apiBaseUrl = apiBaseUrl
      ..bearerToken = token;
    ref
        .read(mapNetworkAuthProvider)
        .setCredentials(apiBaseUrl: apiBaseUrl, token: token);
  }

  void _clearActiveCredentials({bool clearBaseUrl = false}) {
    final sessionCtx = ref.read(authSessionContextProvider);
    if (clearBaseUrl) sessionCtx.apiBaseUrl = null;
    sessionCtx.bearerToken = null;
    ref.read(mapNetworkAuthProvider).clearCredentials();
  }

  void _failSignIn({String? errorMessage, String? noticeMessage}) {
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      errorMessage: errorMessage,
      noticeMessage: noticeMessage,
    );
  }

  Future<void> bootstrap() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await ref.read(themeModeProvider.notifier).hydrate(prefs);
    } catch (_) {
      // Fall back to default dark theme if preferences fail to initialize.
    }

    final configStore = ref.read(serverConfigStoreProvider);
    final tokenStore = ref.read(tokenStoreProvider);
    final lockedUrl = ref.read(lockedServerUrlProvider);
    final normalizedLocked = lockedUrl != null
        ? normalizeServerUrl(lockedUrl).normalized
        : null;

    var config = await configStore.load();
    var stored = await tokenStore.readSession();

    // If this build is locked to a fixed server, discard stale state from other hosts.
    if (normalizedLocked != null &&
        config != null &&
        config.displayUrl != normalizedLocked) {
      await tokenStore.clearSession();
      await configStore.clear();
      config = null;
      stored = null;
    }

    if (config == null || stored == null) {
      ref.read(authSessionContextProvider).apiBaseUrl = config?.apiBaseUrl;
      _clearActiveCredentials();
      state = AuthState(
        status: AuthStatus.unauthenticated,
        serverConfig: config,
      );
      return;
    }

    _setActiveCredentials(config.apiBaseUrl, stored.token);

    final cachedProfile = UserProfile.tryFromCacheJson(stored.cachedUserJson);
    await _validateStoredSession(config: config, cachedProfile: cachedProfile);
  }

  Future<void> _validateStoredSession({
    required ServerConfig config,
    required UserProfile? cachedProfile,
  }) async {
    final authApi = ref.read(authApiProvider);
    final tokenStore = ref.read(tokenStoreProvider);

    try {
      final freshUser = await authApi.fetchCurrentUser();
      await tokenStore.updateCachedUserJson(freshUser.toCacheJson());
      state = AuthState(
        status: AuthStatus.authenticated,
        user: freshUser,
        serverConfig: config,
        connectionMode: ConnectionMode.online,
      );
    } on ApiError catch (err) {
      if (err is UnauthorizedApiError || err is ForbiddenApiError) {
        await tokenStore.clearSession();
        _clearActiveCredentials();
        state = AuthState(
          status: AuthStatus.unauthenticated,
          serverConfig: config,
          errorMessage: err.userMessage,
        );
        return;
      }
      // Offline / unreachable server: keep cached hiker session usable in airplane mode.
      if (cachedProfile != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          user: cachedProfile,
          serverConfig: config,
          connectionMode: ConnectionMode.offlineCached,
        );
      } else {
        state = AuthState(
          status: AuthStatus.unauthenticated,
          serverConfig: config,
          errorMessage: err.userMessage,
        );
      }
    }
  }

  Future<void> signInWithSso(String rawUrl) async {
    if (state.status == AuthStatus.authenticating) return;

    final effectiveRawUrl = ref.read(lockedServerUrlProvider) ?? rawUrl;

    state = state.copyWith(
      status: AuthStatus.authenticating,
      errorMessage: null,
      noticeMessage: null,
    );

    final authApi = ref.read(authApiProvider);
    final health = await authApi.checkHealth(effectiveRawUrl);
    if (!health.ok || health.config == null) {
      _failSignIn(errorMessage: health.errorMessage);
      return;
    }

    final config = health.config!;
    await ref.read(serverConfigStoreProvider).save(config);
    ref.read(authSessionContextProvider).apiBaseUrl = config.apiBaseUrl;
    state = state.copyWith(serverConfig: config);

    final pkce = generatePkcePair();
    final loginUri = authApi.buildMobileLoginUri(
      apiBaseUrl: config.apiBaseUrl,
      codeChallenge: pkce.challenge,
    );

    Uri callbackUri;
    try {
      callbackUri = await ref
          .read(ssoLauncherProvider)
          .authenticate(
            authorizationUrl: loginUri,
            callbackScheme: mobileCallbackScheme,
          );
    } on SsoCancelledException {
      _failSignIn(noticeMessage: 'Anulowano logowanie.');
      return;
    } catch (_) {
      _failSignIn(
        errorMessage: 'Nie udało się otworzyć przeglądarki logowania.',
      );
      return;
    }

    final callbackError = callbackUri.queryParameters['error'];
    if (callbackError != null && callbackError.isNotEmpty) {
      _failSignIn(errorMessage: mapSsoErrorCode(callbackError));
      return;
    }

    final code = callbackUri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      _failSignIn(errorMessage: mapSsoErrorCode('oidc_failed'));
      return;
    }

    try {
      final session = await authApi.exchangeMobileCode(
        apiBaseUrl: config.apiBaseUrl,
        code: code,
        codeVerifier: pkce.verifier,
        deviceName: devicePlatformLabel(),
      );
      await ref
          .read(tokenStoreProvider)
          .saveSession(
            token: session.sessionToken,
            expiresAt: session.expiresAt,
            cachedUserJson: session.user.toCacheJson(),
          );
      _setActiveCredentials(config.apiBaseUrl, session.sessionToken);
      state = AuthState(
        status: AuthStatus.authenticated,
        user: session.user,
        serverConfig: config,
        connectionMode: ConnectionMode.online,
      );
    } on ApiError catch (err) {
      _failSignIn(errorMessage: err.userMessage);
    }
  }

  Future<void> refreshSession() async {
    final config = state.serverConfig;
    final currentUser = state.user;
    if (state.status != AuthStatus.authenticated ||
        config == null ||
        state.isRefreshingSession) {
      return;
    }

    state = state.copyWith(isRefreshingSession: true, errorMessage: null);
    await _validateStoredSession(config: config, cachedProfile: currentUser);
    state = state.copyWith(isRefreshingSession: false);
  }

  Future<void> logout() async {
    if (state.isLoggingOut) return;
    state = state.copyWith(isLoggingOut: true, errorMessage: null);

    try {
      await ref
          .read(authApiProvider)
          .logout()
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Always revoke local credentials quickly even when offline or server unreachable.
    }

    await _revokeLocalSession();
    state = AuthState(
      status: AuthStatus.unauthenticated,
      serverConfig: state.serverConfig,
    );
  }

  void handleUnauthorized() {
    if (state.status != AuthStatus.authenticated) return;
    unawaited(_revokeLocalSession());
    state = AuthState(
      status: AuthStatus.unauthenticated,
      serverConfig: state.serverConfig,
      errorMessage: 'Sesja wygasła. Zaloguj się ponownie.',
    );
  }

  /// Immediate local logout triggered by WebSocket `session_revoked`.
  void handleSessionRevoked(String reason) {
    unawaited(_revokeLocalSession());
    final message = switch (reason) {
      'account_disabled' =>
        'Twoje konto zostało wyłączone przez administratora.',
      'backchannel_logout' => 'Wylogowano zdalnie przez dostawcę logowania.',
      _ => 'Sesja została unieważniona. Zaloguj się ponownie.',
    };
    state = AuthState(
      status: AuthStatus.unauthenticated,
      serverConfig: state.serverConfig,
      errorMessage: message,
    );
  }

  Future<void> _revokeLocalSession() async {
    await ref.read(tokenStoreProvider).clearSession();
    _clearActiveCredentials();
    ref.read(realtimeClientProvider).stop();
    unawaited(_clearLocalCacheSafely());
  }

  Future<void> _clearLocalCacheSafely() async {
    try {
      final packs = await ref.read(offlinePacksDaoProvider).listPacks();
      final adapter = ref.read(offlineMapAdapterProvider);
      for (final p in packs) {
        await cleanupOfflinePackFiles(
          adapter,
          packId: p.id,
          regionIds: parseRegionIdsJson(jsonDecode(p.regionIdsJson)),
        );
      }
    } catch (_) {}
    try {
      await ref.read(routesDaoProvider).clearAllUserData();
    } catch (_) {}
  }

  void clearMessages() {
    if (state.errorMessage == null && state.noticeMessage == null) return;
    state = state.copyWith(errorMessage: null, noticeMessage: null);
  }

  /// Updates the in-memory and Keystore-cached `UserProfile.mapSettings` after local or WS sync.
  Future<void> updateCachedMapSettings(UserMapSettings mapSettings) async {
    final user = state.user;
    if (user == null || user.mapSettings == mapSettings) return;
    final updatedUser = user.copyWith(mapSettings: mapSettings);
    state = state.copyWith(user: updatedUser);
    try {
      await ref
          .read(tokenStoreProvider)
          .updateCachedUserJson(updatedUser.toCacheJson());
    } catch (_) {}
  }
}
