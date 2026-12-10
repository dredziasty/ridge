import 'dart:convert';

import '../../../shared/api/server_config.dart';
import '../../../shared/ui/route_colors.dart';

/// Server-synced user map preferences (shared between Ridge Web and Mobile).
class UserMapSettings {
  const UserMapSettings({
    this.planningRouteColor = RouteColors.defaultPlanningHex,
    this.displayRouteColor = RouteColors.defaultDisplayHex,
  });

  static const UserMapSettings defaults = UserMapSettings();

  factory UserMapSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return defaults;
    return UserMapSettings(
      planningRouteColor: RouteColors.sanitizeHex(
        json['planning_route_color'] is String
            ? json['planning_route_color'] as String
            : null,
        fallback: RouteColors.defaultPlanningHex,
      ),
      displayRouteColor: RouteColors.sanitizeHex(
        json['display_route_color'] is String
            ? json['display_route_color'] as String
            : null,
        fallback: RouteColors.defaultDisplayHex,
      ),
    );
  }

  final String planningRouteColor;
  final String displayRouteColor;

  UserMapSettings copyWith({
    String? planningRouteColor,
    String? displayRouteColor,
  }) {
    return UserMapSettings(
      planningRouteColor: planningRouteColor ?? this.planningRouteColor,
      displayRouteColor: displayRouteColor ?? this.displayRouteColor,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'planning_route_color': planningRouteColor,
    'display_route_color': displayRouteColor,
  };

  @override
  bool operator ==(Object other) {
    return other is UserMapSettings &&
        other.planningRouteColor == planningRouteColor &&
        other.displayRouteColor == displayRouteColor;
  }

  @override
  int get hashCode => Object.hash(planningRouteColor, displayRouteColor);
}

enum UserRole {
  admin,
  user;

  static UserRole fromRaw(String? raw) {
    return raw == 'admin' ? UserRole.admin : UserRole.user;
  }

  String get rawValue => this == UserRole.admin ? 'admin' : 'user';

  String get polishLabel =>
      this == UserRole.admin ? 'Administrator' : 'Użytkownik';
}

/// Mapped immutable domain user profile used across screens and controllers.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.mapSettings = UserMapSettings.defaults,
  });

  final String id;
  final String username;
  final String displayName;
  final UserRole role;
  final UserMapSettings mapSettings;

  UserProfile copyWith({UserMapSettings? mapSettings}) {
    return UserProfile(
      id: id,
      username: username,
      displayName: displayName,
      role: role,
      mapSettings: mapSettings ?? this.mapSettings,
    );
  }

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  String get initials {
    final parts = effectiveName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) {
      return parts.first.charactersFirst(2).toUpperCase();
    }
    return '${parts.first.charactersFirst(1)}${parts.last.charactersFirst(1)}'
        .toUpperCase();
  }

  String toCacheJson() {
    return jsonEncode(<String, Object?>{
      'id': id,
      'username': username,
      'display_name': displayName,
      'role': role.rawValue,
      'map_settings': mapSettings.toJson(),
    });
  }

  static UserProfile? tryFromCacheJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return null;
      return UserProfileDto.fromJson(
        Map<String, dynamic>.from(decoded),
      ).toDomain();
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) {
    return other is UserProfile &&
        other.id == id &&
        other.username == username &&
        other.displayName == displayName &&
        other.role == role &&
        other.mapSettings == mapSettings;
  }

  @override
  int get hashCode => Object.hash(id, username, displayName, role, mapSettings);
}

extension _StringPrefix on String {
  String charactersFirst(int count) {
    final runesList = runes.take(count).toList();
    return String.fromCharCodes(runesList);
  }
}

class AuthSession {
  const AuthSession({
    required this.sessionToken,
    required this.expiresAt,
    required this.user,
  });

  final String sessionToken;
  final DateTime expiresAt;
  final UserProfile user;
}

/// Explicit DTO for `GET /auth/me` and `MobileSessionResponseDto.user`.
class UserProfileDto {
  const UserProfileDto({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.mapSettings,
  });

  factory UserProfileDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final username = json['username'];
    if (id is! String ||
        id.isEmpty ||
        username is! String ||
        username.isEmpty) {
      throw const FormatException('Missing required user profile fields');
    }
    final displayName = json['display_name'];
    final role = json['role'];
    final rawMapSettings = json['map_settings'];
    final mapSettings = rawMapSettings is Map<Object?, Object?>
        ? UserMapSettings.fromJson(Map<String, dynamic>.from(rawMapSettings))
        : UserMapSettings.defaults;
    return UserProfileDto(
      id: id,
      username: username,
      displayName: displayName is String ? displayName : '',
      role: role is String ? role : 'user',
      mapSettings: mapSettings,
    );
  }

  final String id;
  final String username;
  final String displayName;
  final String role;
  final UserMapSettings mapSettings;

  UserProfile toDomain() {
    return UserProfile(
      id: id,
      username: username,
      displayName: displayName,
      role: UserRole.fromRaw(role),
      mapSettings: mapSettings,
    );
  }
}

/// Explicit DTO for `POST /auth/mobile/exchange`.
class MobileSessionResponseDto {
  const MobileSessionResponseDto({
    required this.sessionToken,
    required this.expiresAt,
    required this.user,
  });

  factory MobileSessionResponseDto.fromJson(Map<String, dynamic> json) {
    final token = json['session_token'];
    final expiresAt = json['expires_at'];
    final userRaw = json['user'];
    if (token is! String ||
        token.isEmpty ||
        expiresAt is! String ||
        userRaw is! Map<Object?, Object?>) {
      throw const FormatException('Invalid mobile session exchange payload');
    }
    final parsedExpires = DateTime.tryParse(expiresAt);
    if (parsedExpires == null) {
      throw const FormatException('Invalid expires_at timestamp');
    }
    return MobileSessionResponseDto(
      sessionToken: token,
      expiresAt: parsedExpires,
      user: UserProfileDto.fromJson(Map<String, dynamic>.from(userRaw)),
    );
  }

  final String sessionToken;
  final DateTime expiresAt;
  final UserProfileDto user;

  AuthSession toDomain() {
    return AuthSession(
      sessionToken: sessionToken,
      expiresAt: expiresAt,
      user: user.toDomain(),
    );
  }
}

/// Explicit DTO for `POST /auth/logout`.
class LogoutResponseDto {
  const LogoutResponseDto({required this.ok, this.endSessionUrl});

  factory LogoutResponseDto.fromJson(Map<String, dynamic> json) {
    return LogoutResponseDto(
      ok: json['ok'] == true,
      endSessionUrl: json['end_session_url'] is String
          ? json['end_session_url'] as String
          : null,
    );
  }

  final bool ok;
  final String? endSessionUrl;
}

enum AuthStatus { initializing, unauthenticated, authenticating, authenticated }

enum ConnectionMode { unknown, online, offlineCached }

class AuthState {
  const AuthState({
    this.status = AuthStatus.initializing,
    this.user,
    this.serverConfig,
    this.connectionMode = ConnectionMode.unknown,
    this.errorMessage,
    this.noticeMessage,
    this.isRefreshingSession = false,
    this.isLoggingOut = false,
  });

  final AuthStatus status;
  final UserProfile? user;
  final ServerConfig? serverConfig;
  final ConnectionMode connectionMode;
  final String? errorMessage;
  final String? noticeMessage;
  final bool isRefreshingSession;
  final bool isLoggingOut;

  static const Object _sentinel = Object();

  AuthState copyWith({
    AuthStatus? status,
    Object? user = _sentinel,
    Object? serverConfig = _sentinel,
    ConnectionMode? connectionMode,
    Object? errorMessage = _sentinel,
    Object? noticeMessage = _sentinel,
    bool? isRefreshingSession,
    bool? isLoggingOut,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: identical(user, _sentinel) ? this.user : user as UserProfile?,
      serverConfig: identical(serverConfig, _sentinel)
          ? this.serverConfig
          : serverConfig as ServerConfig?,
      connectionMode: connectionMode ?? this.connectionMode,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
      noticeMessage: identical(noticeMessage, _sentinel)
          ? this.noticeMessage
          : noticeMessage as String?,
      isRefreshingSession: isRefreshingSession ?? this.isRefreshingSession,
      isLoggingOut: isLoggingOut ?? this.isLoggingOut,
    );
  }
}

/// Maps Ridge callback `?error=` query codes to Polish user messages.
String mapSsoErrorCode(String code) {
  return switch (code) {
    'access_denied' => 'To konto nie ma dostępu do Ridge.',
    'account_disabled' => 'Konto zostało dezaktywowane.',
    'oidc_unavailable' =>
      'Logowanie jest chwilowo niedostępne. Spróbuj za chwilę.',
    _ => 'Nie udało się zalogować. Spróbuj ponownie.',
  };
}
