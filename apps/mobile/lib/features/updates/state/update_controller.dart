import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/platform/app_updater_platform.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../api/releases_api.dart';
import '../model/update_models.dart';

const String _lastCheckedPrefKey = 'ridge_mobile_update_last_checked_ms';
const Duration _backgroundCheckThrottle = Duration(hours: 6);

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

class UpdateController extends Notifier<UpdateState> {
  bool _initialized = false;
  bool _checking = false;
  CancelToken? _downloadCancelToken;

  @override
  UpdateState build() {
    final platform = ref.watch(appUpdaterPlatformProvider);
    ref.onDispose(() {
      _downloadCancelToken?.cancel();
      _downloadCancelToken = null;
    });
    if (!_initialized) {
      _initialized = true;
      unawaited(Future.microtask(_loadInstalledInfoAndCleanup));
    }
    return UpdateState(isSupportedPlatform: platform.isSupported);
  }

  Future<void> _loadInstalledInfoAndCleanup() async {
    final platform = ref.read(appUpdaterPlatformProvider);
    final installed = await platform.getInstalledAppInfo();
    state = state.copyWith(
      installedInfo: installed,
      isSupportedPlatform: platform.isSupported,
    );
    await ref
        .read(releasesRepositoryProvider)
        .cleanupStaleApks(currentVersionCode: installed.versionCode);
  }

  /// Checks the self-hosted Ridge server for a newer release.
  ///
  /// When [force] is `false`, skips when offline, on unsupported platforms, or
  /// within the 6-hour throttle window, and swallows network errors silently so
  /// hikers offline in the mountains are never interrupted.
  Future<void> checkForUpdates({
    bool force = false,
    bool showCheckingState = true,
  }) async {
    if (_checking) return;
    if (state.status == UpdateStatus.downloading ||
        state.status == UpdateStatus.verifying) {
      return;
    }

    final auth = ref.read(authControllerProvider);
    if (auth.status != AuthStatus.authenticated) return;

    final platform = ref.read(appUpdaterPlatformProvider);
    if (!platform.isSupported) {
      if (force) {
        state = state.copyWith(
          isSupportedPlatform: false,
          status: UpdateStatus.idle,
          message: 'Automatyczne aktualizacje APK działają na Androidzie.',
        );
      }
      return;
    }

    if (!force && auth.connectionMode != ConnectionMode.online) {
      return;
    }

    if (!force && await _isWithinThrottleWindow()) {
      return;
    }

    _checking = true;
    final previousStatus = state.status;
    if (force && showCheckingState) {
      state = state.copyWith(status: UpdateStatus.checking, message: null);
    }

    try {
      final installed = await platform.getInstalledAppInfo();
      final preferredAbi = installed.supportedAbis.isNotEmpty
          ? installed.supportedAbis.first
          : null;
      final latest = await ref
          .read(releasesRepositoryProvider)
          .fetchLatestRelease(preferredAbi: preferredAbi);
      await _recordCheckTimestamp();

      if (latest == null || !isNewerRelease(latest, installed)) {
        state = state.copyWith(
          installedInfo: installed,
          status: force ? UpdateStatus.upToDate : UpdateStatus.idle,
          latestRelease: latest,
          selectedArtifact: null,
          downloadedFilePath: null,
          message: force ? 'Masz najnowszą wersję aplikacji.' : null,
        );
        return;
      }

      final artifact = selectBestArtifact(latest, installed.supportedAbis);
      if (artifact == null) {
        state = state.copyWith(
          installedInfo: installed,
          latestRelease: latest,
          selectedArtifact: null,
          status: force ? UpdateStatus.error : UpdateStatus.idle,
          message: force
              ? 'Dostępne jest wydanie v${latest.versionName}, ale brak pliku dla architektury tego urządzenia.'
              : null,
        );
        return;
      }

      state = state.copyWith(
        installedInfo: installed,
        status: UpdateStatus.available,
        latestRelease: latest,
        selectedArtifact: artifact,
        downloadedBytes: 0,
        totalBytes: artifact.sizeBytes,
        message: null,
      );
    } on ApiError catch (err) {
      if (force) {
        state = state.copyWith(
          status: UpdateStatus.error,
          message: err.userMessage,
        );
      } else {
        state = state.copyWith(status: previousStatus);
      }
    } catch (_) {
      if (force) {
        state = state.copyWith(
          status: UpdateStatus.error,
          message: 'Nie udało się sprawdzić aktualizacji.',
        );
      } else {
        state = state.copyWith(status: previousStatus);
      }
    } finally {
      _checking = false;
    }
  }

  /// Downloads the selected APK, verifies its SHA-256 digest, and starts installation.
  Future<void> downloadAndInstall() async {
    final release = state.latestRelease;
    final artifact = state.selectedArtifact;
    if (release == null || artifact == null) return;
    if (state.status == UpdateStatus.downloading ||
        state.status == UpdateStatus.verifying) {
      return;
    }

    final cancelToken = CancelToken();
    _downloadCancelToken = cancelToken;

    state = state.copyWith(
      status: UpdateStatus.downloading,
      downloadedBytes: 0,
      totalBytes: artifact.sizeBytes,
      message: null,
    );

    try {
      final apkPath = await ref
          .read(releasesRepositoryProvider)
          .downloadAndVerifyApk(
            release: release,
            artifact: artifact,
            cancelToken: cancelToken,
            onProgress: (received, total) {
              state = state.copyWith(
                downloadedBytes: received,
                totalBytes: total > 0 ? total : artifact.sizeBytes,
              );
            },
            onVerifying: () {
              state = state.copyWith(status: UpdateStatus.verifying);
            },
          );

      _downloadCancelToken = null;
      await _launchInstallerOrRequestPermission(apkPath);
    } on ApkDownloadCancelledException {
      _downloadCancelToken = null;
      state = state.copyWith(
        status: UpdateStatus.available,
        downloadedBytes: 0,
        message: 'Anulowano pobieranie aktualizacji.',
      );
    } on ApkChecksumMismatchException {
      _downloadCancelToken = null;
      state = state.copyWith(
        status: UpdateStatus.error,
        downloadedFilePath: null,
        message:
            'Błąd weryfikacji integralności pliku (SHA-256). Spróbuj pobrać ponownie.',
      );
    } on ApiError catch (err) {
      _downloadCancelToken = null;
      state = state.copyWith(
        status: UpdateStatus.error,
        message: err.userMessage,
      );
    } catch (_) {
      _downloadCancelToken = null;
      state = state.copyWith(
        status: UpdateStatus.error,
        message: 'Nie udało się pobrać pliku aktualizacji.',
      );
    }
  }

  void cancelDownload() {
    _downloadCancelToken?.cancel();
    _downloadCancelToken = null;
  }

  Future<void> openInstallPermissionSettings() async {
    try {
      await ref
          .read(appUpdaterPlatformProvider)
          .openUnknownAppSourcesSettings();
    } catch (_) {
      state = state.copyWith(
        status: UpdateStatus.error,
        message: 'Nie udało się otworzyć ustawień instalacji w Androidzie.',
      );
    }
  }

  Future<void> installDownloadedApk() async {
    final path = state.downloadedFilePath;
    if (path == null || path.isEmpty) {
      await downloadAndInstall();
      return;
    }
    await _launchInstallerOrRequestPermission(path);
  }

  /// Called when the app returns to foreground (e.g. after granting unknown-sources permission).
  Future<void> onAppResumed() async {
    if (state.status != UpdateStatus.permissionRequired) return;
    final path = state.downloadedFilePath;
    if (path == null || path.isEmpty) return;

    final allowed = await ref
        .read(appUpdaterPlatformProvider)
        .canRequestPackageInstalls();
    if (allowed) {
      await _launchInstallerOrRequestPermission(path);
    }
  }

  void resetForLogout() {
    cancelDownload();
    state = UpdateState(
      installedInfo: state.installedInfo,
      isSupportedPlatform: state.isSupportedPlatform,
    );
  }

  Future<void> _launchInstallerOrRequestPermission(String apkPath) async {
    final platform = ref.read(appUpdaterPlatformProvider);
    final allowed = await platform.canRequestPackageInstalls();
    if (!allowed) {
      state = state.copyWith(
        status: UpdateStatus.permissionRequired,
        downloadedFilePath: apkPath,
        message:
            'Android wymaga jednorazowego zezwolenia dla aplikacji Ridge na instalowanie aktualizacji.',
      );
      return;
    }

    try {
      await platform.installApk(apkPath);
      state = state.copyWith(
        status: UpdateStatus.readyToInstall,
        downloadedFilePath: apkPath,
        message: 'Otwarto systemowy instalator Androida.',
      );
    } catch (_) {
      state = state.copyWith(
        status: UpdateStatus.error,
        downloadedFilePath: apkPath,
        message: 'Nie udało się uruchomić instalatora Androida.',
      );
    }
  }

  Future<bool> _isWithinThrottleWindow() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      final lastMs = prefs.getInt(_lastCheckedPrefKey);
      if (lastMs == null) return false;
      final elapsed = DateTime.now().millisecondsSinceEpoch - lastMs;
      return elapsed >= 0 && elapsed < _backgroundCheckThrottle.inMilliseconds;
    } catch (_) {
      return false;
    }
  }

  Future<void> _recordCheckTimestamp() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setInt(
        _lastCheckedPrefKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }
}
