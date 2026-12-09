import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/pkce.dart';

void main() {
  test('computes RFC 7636 Appendix B S256 challenge vector', () {
    const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
    expect(
      computePkceChallenge(verifier),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
  });

  test(
    'generatePkcePair creates 43-char URL-safe base64url verifier and matching challenge',
    () {
      final pair1 = generatePkcePair();
      final pair2 = generatePkcePair();
      final urlSafe = RegExp(r'^[A-Za-z0-9_-]{43}$');

      expect(urlSafe.hasMatch(pair1.verifier), isTrue);
      expect(urlSafe.hasMatch(pair1.challenge), isTrue);
      expect(computePkceChallenge(pair1.verifier), pair1.challenge);
      expect(pair1.verifier, isNot(equals(pair2.verifier)));

      // Deterministic seeded test
      final det = generatePkcePair(random: Random(42));
      expect(det.verifier.length, 43);
      expect(computePkceChallenge(det.verifier), det.challenge);
    },
  );
}
