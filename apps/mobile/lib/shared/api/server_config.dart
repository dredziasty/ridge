import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _displayUrlPrefKey = 'ridge_server_display_url';
const String _apiBaseUrlPrefKey = 'ridge_server_api_base_url';

/// Optional build-time server URL injected via `--dart-define=RIDGE_DEFAULT_SERVER_URL=...`.
///
/// When non-empty, the mobile app locks authentication strictly to this server
/// and hides the server address input on the login screen.
const String buildTimeServerUrl = String.fromEnvironment(
  'RIDGE_DEFAULT_SERVER_URL',
);

/// Non-null when this build is bound to a single fixed Ridge server URL.
final lockedServerUrlProvider = Provider<String?>((ref) {
  final trimmed = buildTimeServerUrl.trim();
  return trimmed.isEmpty ? null : trimmed;
});

/// Persisted self-hosted Ridge server endpoint configuration.
class ServerConfig {
  const ServerConfig({required this.displayUrl, required this.apiBaseUrl});

  /// User-facing server root URL (e.g. `https://ridge.example.com`).
  final String displayUrl;

  /// Resolved API base URL (e.g. `https://ridge.example.com/api` or `http://10.0.2.2:3001`).
  final String apiBaseUrl;

  bool get isCleartext => Uri.parse(apiBaseUrl).scheme == 'http';

  bool get isLocalHost {
    final host = Uri.parse(apiBaseUrl).host.toLowerCase();
    return host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '10.0.2.2' ||
        host == '::1';
  }

  bool get showsCleartextWarning => isCleartext && !isLocalHost;

  @override
  bool operator ==(Object other) {
    return other is ServerConfig &&
        other.displayUrl == displayUrl &&
        other.apiBaseUrl == apiBaseUrl;
  }

  @override
  int get hashCode => Object.hash(displayUrl, apiBaseUrl);
}

class ServerHealthResult {
  const ServerHealthResult._({
    required this.ok,
    this.config,
    this.errorMessage,
  });

  factory ServerHealthResult.ok(ServerConfig config) =>
      ServerHealthResult._(ok: true, config: config);

  factory ServerHealthResult.error(String message) =>
      ServerHealthResult._(ok: false, errorMessage: message);

  final bool ok;
  final ServerConfig? config;
  final String? errorMessage;
}

/// Validates and normalizes a user-entered self-hosted Ridge server URL.
///
/// Returns `null` with an explanatory Polish error when invalid.
({String? normalized, String? error}) normalizeServerUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return (normalized: null, error: 'Podaj adres swojego serwera Ridge.');
  }
  if (trimmed.contains(RegExp(r'\s'))) {
    return (normalized: null, error: 'Adres serwera nie może zawierać spacji.');
  }

  final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(withScheme);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    return (
      normalized: null,
      error: 'Podaj poprawny adres serwera, np. https://ridge.example.com.',
    );
  }
  if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty) {
    return (
      normalized: null,
      error: 'Podaj sam adres serwera bez dodatkowych parametrów.',
    );
  }

  final cleanedPath = uri.path.replaceAll(RegExp(r'/+$'), '');
  final normalized = uri
      .replace(
        scheme: uri.scheme.toLowerCase(),
        host: uri.host.toLowerCase(),
        path: cleanedPath,
      )
      .toString();

  return (normalized: normalized, error: null);
}

/// Checks `GET /health` (and falls back to `GET /api/health` behind Nginx proxy).
Future<ServerHealthResult> probeServerHealth(String rawUrl, {Dio? dio}) async {
  final parsed = normalizeServerUrl(rawUrl);
  if (parsed.normalized == null) {
    return ServerHealthResult.error(
      parsed.error ?? 'Nieprawidłowy adres serwera.',
    );
  }
  final normalized = parsed.normalized!;
  final client =
      dio ??
      Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (_) => true,
        ),
      );

  final candidates = <String>[
    normalized,
    if (!normalized.endsWith('/api')) '$normalized/api',
  ];

  var hadConnectionFailure = false;
  for (final base in candidates) {
    try {
      final resp = await client.get<Object?>(
        '$base/health',
        options: Options(
          headers: const {'Accept': 'application/json'},
          validateStatus: (_) => true,
        ),
      );
      if (resp.statusCode == 200 && _isHealthyPayload(resp.data)) {
        final display = normalized.endsWith('/api')
            ? normalized.substring(0, normalized.length - 4)
            : normalized;
        return ServerHealthResult.ok(
          ServerConfig(displayUrl: display, apiBaseUrl: base),
        );
      }
    } on DioException {
      hadConnectionFailure = true;
    }
  }

  if (hadConnectionFailure) {
    return ServerHealthResult.error(
      'Nie udało się połączyć z serwerem. Sprawdź adres i połączenie z siecią.',
    );
  }
  return ServerHealthResult.error(
    'Pod tym adresem nie znaleziono serwera Ridge.',
  );
}

bool _isHealthyPayload(Object? data) {
  return data is Map<Object?, Object?> && data['status'] == 'ok';
}

abstract class ServerConfigStore {
  Future<ServerConfig?> load();
  Future<void> save(ServerConfig config);
  Future<void> clear();
}

class SharedPrefsServerConfigStore implements ServerConfigStore {
  SharedPrefsServerConfigStore(this._prefsFuture);

  final Future<SharedPreferences> _prefsFuture;

  @override
  Future<ServerConfig?> load() async {
    final prefs = await _prefsFuture;
    final display = prefs.getString(_displayUrlPrefKey);
    final apiBase = prefs.getString(_apiBaseUrlPrefKey);
    if (display == null ||
        display.isEmpty ||
        apiBase == null ||
        apiBase.isEmpty) {
      return null;
    }
    return ServerConfig(displayUrl: display, apiBaseUrl: apiBase);
  }

  @override
  Future<void> save(ServerConfig config) async {
    final prefs = await _prefsFuture;
    await prefs.setString(_displayUrlPrefKey, config.displayUrl);
    await prefs.setString(_apiBaseUrlPrefKey, config.apiBaseUrl);
  }

  @override
  Future<void> clear() async {
    final prefs = await _prefsFuture;
    await prefs.remove(_displayUrlPrefKey);
    await prefs.remove(_apiBaseUrlPrefKey);
  }
}
