import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform-neutral tactile feedback adapter for off-route alerts and UI controls.
abstract interface class HapticsAdapter {
  /// Distinct multi-pulse haptic pattern signaling an off-route departure.
  Future<void> offRouteAlert();

  /// Subtle confirmation tick for scrub snapping or control toggles.
  Future<void> selectionClick();
}

final hapticsAdapterProvider = Provider<HapticsAdapter>((ref) {
  return const PlatformHapticsAdapter();
});

class PlatformHapticsAdapter implements HapticsAdapter {
  const PlatformHapticsAdapter({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'org.ridge.mobile/field_platform';
  final MethodChannel _channel;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> offRouteAlert() async {
    if (_isAndroid) {
      try {
        final handled = await _channel.invokeMethod<bool>('vibrateOffRoute');
        if (handled == true) return;
      } on PlatformException {
        // Fall through to Flutter HapticFeedback.
      } on MissingPluginException {
        // Fall through to Flutter HapticFeedback.
      }
    }
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  @override
  Future<void> selectionClick() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
