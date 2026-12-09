import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

class SsoCancelledException implements Exception {
  const SsoCancelledException();
}

abstract class SsoLauncher {
  Future<Uri> authenticate({
    required Uri authorizationUrl,
    required String callbackScheme,
  });
}

class FlutterWebAuthSsoLauncher implements SsoLauncher {
  const FlutterWebAuthSsoLauncher();

  @override
  Future<Uri> authenticate({
    required Uri authorizationUrl,
    required String callbackScheme,
  }) async {
    try {
      final result = await FlutterWebAuth2.authenticate(
        url: authorizationUrl.toString(),
        callbackUrlScheme: callbackScheme,
      );
      return Uri.parse(result);
    } on PlatformException catch (err) {
      if (err.code == 'CANCELED') {
        throw const SsoCancelledException();
      }
      rethrow;
    }
  }
}

String devicePlatformLabel() {
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'Android',
    TargetPlatform.iOS => 'iOS',
    _ => 'Mobile',
  };
}

final ssoLauncherProvider = Provider<SsoLauncher>((ref) {
  return const FlutterWebAuthSsoLauncher();
});
