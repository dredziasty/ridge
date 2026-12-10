import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/api/server_config.dart';
import '../model/auth_models.dart';

const String _callbackSchemeOverride = String.fromEnvironment(
  'RIDGE_CALLBACK_SCHEME',
);

/// Resolves the custom OIDC deep-link scheme for the active build flavor.
///
/// Release builds use `ridge` (`org.ridge.mobile`); debug/profile builds use
/// `ridge-dev` (`org.ridge.mobile.debug` / `.profile`) so development APKs can
/// install side-by-side with production without OIDC callback collisions.
String resolveMobileCallbackScheme({
  bool isRelease = kReleaseMode,
  String overrideScheme = _callbackSchemeOverride,
}) {
  final trimmed = overrideScheme.trim();
  if (trimmed.isNotEmpty) return trimmed;
  return isRelease ? 'ridge' : 'ridge-dev';
}

String get mobileCallbackScheme => resolveMobileCallbackScheme();
String get mobileRedirectUri => '$mobileCallbackScheme://auth/callback';

class AuthApi {
  const AuthApi({
    required RidgeApiClient client,
    required Future<ServerHealthResult> Function(String) healthProber,
  }) : _client = client,
       _healthProber = healthProber;

  final RidgeApiClient _client;
  final Future<ServerHealthResult> Function(String) _healthProber;

  Future<ServerHealthResult> checkHealth(String rawUrl) {
    return _healthProber(rawUrl);
  }

  Uri buildMobileLoginUri({
    required String apiBaseUrl,
    required String codeChallenge,
    String? redirectUri,
  }) {
    final base = Uri.parse('$apiBaseUrl/auth/mobile/login');
    return base.replace(
      queryParameters: <String, String>{
        'code_challenge': codeChallenge,
        'redirect_uri': redirectUri ?? mobileRedirectUri,
      },
    );
  }

  Future<AuthSession> exchangeMobileCode({
    required String apiBaseUrl,
    required String code,
    required String codeVerifier,
    required String deviceName,
  }) async {
    final json = await _client.postJson(
      '/auth/mobile/exchange',
      baseUrlOverride: apiBaseUrl,
      skipAuth: true,
      notifyUnauthorized: false,
      body: <String, Object?>{
        'code': code,
        'code_verifier': codeVerifier,
        'device_name': deviceName,
      },
    );
    try {
      return MobileSessionResponseDto.fromJson(json).toDomain();
    } on FormatException catch (err) {
      throw InvalidResponseApiError(message: err.message);
    }
  }

  Future<UserProfile> fetchCurrentUser() async {
    final json = await _client.getJson('/auth/me');
    try {
      return UserProfileDto.fromJson(json).toDomain();
    } on FormatException catch (err) {
      throw InvalidResponseApiError(message: err.message);
    }
  }

  Future<UserMapSettings> patchMapSettings({
    String? planningRouteColor,
    String? displayRouteColor,
  }) async {
    final body = <String, Object?>{
      'planning_route_color': ?planningRouteColor,
      'display_route_color': ?displayRouteColor,
    };
    final json = await _client.patchJson('/auth/me/map-settings', body: body);
    return UserMapSettings.fromJson(json);
  }

  Future<LogoutResponseDto> logout() async {
    final json = await _client.postJson(
      '/auth/logout',
      notifyUnauthorized: false,
    );
    return LogoutResponseDto.fromJson(json);
  }
}

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(
    client: ref.watch(apiClientProvider),
    healthProber: ref.watch(serverHealthProberProvider),
  );
});
