import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Immutable RFC 7636 PKCE S256 verifier/challenge pair.
class PkcePair {
  const PkcePair({required this.verifier, required this.challenge});

  final String verifier;
  final String challenge;
}

/// Generates a cryptographically secure 32-byte base64url PKCE verifier (43 chars)
/// and its matching SHA-256 S256 challenge.
PkcePair generatePkcePair({Random? random}) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
  final verifier = _base64UrlNoPad(bytes);
  final challenge = computePkceChallenge(verifier);
  return PkcePair(verifier: verifier, challenge: challenge);
}

/// Computes `BASE64URL-ENCODE(SHA256(ASCII(verifier)))` without trailing `=`.
String computePkceChallenge(String verifier) {
  final digest = sha256.convert(ascii.encode(verifier));
  return _base64UrlNoPad(digest.bytes);
}

String _base64UrlNoPad(List<int> bytes) {
  return base64Url.encode(bytes).replaceAll('=', '');
}
