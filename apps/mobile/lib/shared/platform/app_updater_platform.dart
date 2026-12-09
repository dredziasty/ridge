import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Metadata about the currently running mobile binary.
@immutable
class InstalledAppInfo {
  const InstalledAppInfo({
    required this.versionName,
    required this.versionCode,
    required this.supportedAbis,
  });

  final String versionName;
  final int versionCode;
  final List<String> supportedAbis;

  String get displayVersion => '$versionName (build $versionCode)';

  @override
  bool operator ==(Object other) {
    return other is InstalledAppInfo &&
        other.versionName == versionName &&
        other.versionCode == versionCode &&
        listEquals(other.supportedAbis, supportedAbis);
  }

  @override
  int get hashCode =>
      Object.hash(versionName, versionCode, Object.hashAll(supportedAbis));
}

/// Platform adapter for Android self-hosted APK installation and package info.
abstract class AppUpdaterPlatform {
  bool get isSupported;
  Future<InstalledAppInfo> getInstalledAppInfo();
  Future<bool> canRequestPackageInstalls();
  Future<void> openUnknownAppSourcesSettings();
  Future<void> installApk(String filePath);
}

class MethodChannelAppUpdaterPlatform implements AppUpdaterPlatform {
  const MethodChannelAppUpdaterPlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'org.ridge.mobile/app_updater';
  final MethodChannel _channel;

  @override
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<InstalledAppInfo> getInstalledAppInfo() async {
    if (!isSupported) {
      return const InstalledAppInfo(
        versionName: '1.0.0',
        versionCode: 1,
        supportedAbis: <String>[],
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getAppBuildInfo',
      );
      if (raw == null) {
        return const InstalledAppInfo(
          versionName: '1.0.0',
          versionCode: 1,
          supportedAbis: <String>[],
        );
      }
      final versionName = (raw['versionName'] as String?)?.trim();
      final versionCode = (raw['versionCode'] as num?)?.toInt() ?? 1;
      final abisRaw = raw['supportedAbis'];
      final abis = abisRaw is List
          ? abisRaw.whereType<String>().where((s) => s.isNotEmpty).toList()
          : const <String>[];
      return InstalledAppInfo(
        versionName: (versionName == null || versionName.isEmpty)
            ? '1.0.0'
            : versionName,
        versionCode: versionCode > 0 ? versionCode : 1,
        supportedAbis: abis,
      );
    } on PlatformException {
      return const InstalledAppInfo(
        versionName: '1.0.0',
        versionCode: 1,
        supportedAbis: <String>[],
      );
    } on MissingPluginException {
      return const InstalledAppInfo(
        versionName: '1.0.0',
        versionCode: 1,
        supportedAbis: <String>[],
      );
    }
  }

  @override
  Future<bool> canRequestPackageInstalls() async {
    if (!isSupported) return false;
    final allowed = await _channel.invokeMethod<bool>(
      'canRequestPackageInstalls',
    );
    return allowed ?? false;
  }

  @override
  Future<void> openUnknownAppSourcesSettings() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('openUnknownAppSourcesSettings');
  }

  @override
  Future<void> installApk(String filePath) async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('installApk', <String, Object>{
      'filePath': filePath,
    });
  }
}

final appUpdaterPlatformProvider = Provider<AppUpdaterPlatform>((ref) {
  return const MethodChannelAppUpdaterPlatform();
});
