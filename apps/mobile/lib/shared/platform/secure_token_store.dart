import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const String _tokenKey = 'ridge_session_token';
const String _expiresAtKey = 'ridge_session_expires_at';
const String _cachedUserKey = 'ridge_cached_user_profile';

class StoredSession {
  const StoredSession({
    required this.token,
    this.expiresAt,
    this.cachedUserJson,
  });

  final String token;
  final DateTime? expiresAt;
  final String? cachedUserJson;
}

abstract class TokenStore {
  Future<StoredSession?> readSession();
  Future<void> saveSession({
    required String token,
    required DateTime expiresAt,
    required String cachedUserJson,
  });
  Future<void> updateCachedUserJson(String cachedUserJson);
  Future<void> clearSession();
}

/// Hardware-backed secure storage (Android Keystore / iOS Keychain).
class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<StoredSession?> readSession() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) {
      return null;
    }
    final rawExpires = await _storage.read(key: _expiresAtKey);
    final cachedUserJson = await _storage.read(key: _cachedUserKey);
    return StoredSession(
      token: token,
      expiresAt: rawExpires != null ? DateTime.tryParse(rawExpires) : null,
      cachedUserJson: cachedUserJson,
    );
  }

  @override
  Future<void> saveSession({
    required String token,
    required DateTime expiresAt,
    required String cachedUserJson,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(
      key: _expiresAtKey,
      value: expiresAt.toUtc().toIso8601String(),
    );
    await _storage.write(key: _cachedUserKey, value: cachedUserJson);
  }

  @override
  Future<void> updateCachedUserJson(String cachedUserJson) async {
    await _storage.write(key: _cachedUserKey, value: cachedUserJson);
  }

  @override
  Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _expiresAtKey);
    await _storage.delete(key: _cachedUserKey);
  }
}

final tokenStoreProvider = Provider<TokenStore>((ref) {
  return SecureTokenStore();
});
