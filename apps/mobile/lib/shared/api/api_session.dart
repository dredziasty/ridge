import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef TokenReader = String? Function();
typedef BaseUrlReader = String? Function();
typedef UnauthorizedCallback = void Function();

/// Mutable transport session holder populated by AuthController.
class AuthSessionContext {
  String? apiBaseUrl;
  String? bearerToken;
  UnauthorizedCallback? onUnauthorized;
}

final authSessionContextProvider = Provider<AuthSessionContext>((ref) {
  return AuthSessionContext();
});

/// Generates an ephemeral per-launch client identifier (`[A-Za-z0-9_-]{1,64}`)
/// sent in `X-Ridge-Client-Id` to suppress WebSocket self-echoes.
String generateRidgeClientId({Random? random}) {
  final rng = random ?? Random.secure();
  final buffer = StringBuffer('mob_');
  for (var i = 0; i < 16; i++) {
    buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}
