import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Platform-neutral screen wake-lock interface for active mountain navigation.
abstract interface class WakelockAdapter {
  Future<void> setEnabled(bool enabled);
}

final wakelockAdapterProvider = Provider<WakelockAdapter>((ref) {
  return const WakelockPlusAdapter();
});

class WakelockPlusAdapter implements WakelockAdapter {
  const WakelockPlusAdapter();

  bool get _isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> setEnabled(bool enabled) async {
    if (!_isSupported) return;
    try {
      await WakelockPlus.toggle(enable: enabled);
    } catch (_) {
      // Ignore platform channel failures on headless/unsupported hosts.
    }
  }
}
