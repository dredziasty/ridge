import 'package:flutter/foundation.dart';

import '../../../shared/platform/app_updater_platform.dart';

@immutable
class MobileReleaseArtifact {
  const MobileReleaseArtifact({
    required this.id,
    required this.abi,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadUrl,
  });

  final String id;
  final String abi;
  final String fileName;
  final int sizeBytes;
  final String sha256;
  final String downloadUrl;
}

@immutable
class MobileRelease {
  const MobileRelease({
    required this.id,
    required this.platform,
    required this.versionName,
    required this.versionCode,
    required this.changelog,
    required this.publishedAt,
    required this.artifacts,
    this.recommendedArtifact,
  });

  final String id;
  final String platform;
  final String versionName;
  final int versionCode;
  final String changelog;
  final DateTime? publishedAt;
  final List<MobileReleaseArtifact> artifacts;
  final MobileReleaseArtifact? recommendedArtifact;
}

enum UpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  verifying,
  permissionRequired,
  readyToInstall,
  error,
}

@immutable
class UpdateState {
  const UpdateState({
    this.installedInfo = const InstalledAppInfo(
      versionName: '1.0.0',
      versionCode: 1,
      supportedAbis: <String>[],
    ),
    this.status = UpdateStatus.idle,
    this.latestRelease,
    this.selectedArtifact,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.downloadedFilePath,
    this.message,
    this.isSupportedPlatform = true,
  });

  final InstalledAppInfo installedInfo;
  final UpdateStatus status;
  final MobileRelease? latestRelease;
  final MobileReleaseArtifact? selectedArtifact;
  final int downloadedBytes;
  final int totalBytes;
  final String? downloadedFilePath;
  final String? message;
  final bool isSupportedPlatform;

  bool get hasAvailableUpdate {
    final release = latestRelease;
    if (release == null || selectedArtifact == null) return false;
    return isNewerRelease(release, installedInfo) &&
        status != UpdateStatus.upToDate;
  }

  double? get downloadProgress {
    if (totalBytes <= 0) return null;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  static const Object _unset = Object();

  UpdateState copyWith({
    InstalledAppInfo? installedInfo,
    UpdateStatus? status,
    Object? latestRelease = _unset,
    Object? selectedArtifact = _unset,
    int? downloadedBytes,
    int? totalBytes,
    Object? downloadedFilePath = _unset,
    Object? message = _unset,
    bool? isSupportedPlatform,
  }) {
    return UpdateState(
      installedInfo: installedInfo ?? this.installedInfo,
      status: status ?? this.status,
      latestRelease: identical(latestRelease, _unset)
          ? this.latestRelease
          : latestRelease as MobileRelease?,
      selectedArtifact: identical(selectedArtifact, _unset)
          ? this.selectedArtifact
          : selectedArtifact as MobileReleaseArtifact?,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedFilePath: identical(downloadedFilePath, _unset)
          ? this.downloadedFilePath
          : downloadedFilePath as String?,
      message: identical(message, _unset) ? this.message : message as String?,
      isSupportedPlatform: isSupportedPlatform ?? this.isSupportedPlatform,
    );
  }
}

/// Strictly compares Android integer `versionCode` (matching Android OS rules).
bool isNewerRelease(MobileRelease remote, InstalledAppInfo installed) {
  return remote.versionCode > installed.versionCode;
}

/// Selects the best APK artifact for the device's [supportedAbis].
///
/// Priority:
/// 1. First ABI in [supportedAbis] that matches an available artifact.
/// 2. `universal` artifact fallback.
/// 3. If [supportedAbis] is empty (e.g. non-Android test), `recommendedArtifact` or first artifact.
MobileReleaseArtifact? selectBestArtifact(
  MobileRelease release,
  List<String> supportedAbis,
) {
  if (release.artifacts.isEmpty) return null;

  for (final abi in supportedAbis) {
    final normalized = abi.trim().toLowerCase();
    for (final artifact in release.artifacts) {
      if (artifact.abi.toLowerCase() == normalized) {
        return artifact;
      }
    }
  }

  for (final artifact in release.artifacts) {
    if (artifact.abi.toLowerCase() == 'universal') {
      return artifact;
    }
  }

  if (supportedAbis.isEmpty) {
    return release.recommendedArtifact ?? release.artifacts.first;
  }

  return null;
}

String formatUpdateSize(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} MB';
}
