import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/updates/api/releases_api.dart';
import 'package:ridge_mobile/features/updates/model/update_models.dart';
import 'package:ridge_mobile/features/updates/state/update_controller.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/platform/app_updater_platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

class _FakePlatform implements AppUpdaterPlatform {
  _FakePlatform({this.canInstall = true});

  @override
  bool get isSupported => true;

  final InstalledAppInfo installed = const InstalledAppInfo(
    versionName: '1.0.0',
    versionCode: 1,
    supportedAbis: ['arm64-v8a'],
  );
  bool canInstall;
  int openSettingsCalls = 0;
  final List<String> installedPaths = <String>[];

  @override
  Future<InstalledAppInfo> getInstalledAppInfo() async => installed;

  @override
  Future<bool> canRequestPackageInstalls() async => canInstall;

  @override
  Future<void> openUnknownAppSourcesSettings() async {
    openSettingsCalls += 1;
  }

  @override
  Future<void> installApk(String filePath) async {
    installedPaths.add(filePath);
  }
}

class _FakeReleasesRepository implements ReleasesRepository {
  MobileRelease? latest;
  Object? fetchError;
  Object? downloadError;
  String downloadedPath = '/cache/updates/ridge-2-arm64-v8a.apk';
  int fetchCalls = 0;
  int cleanupCalls = 0;

  @override
  Future<MobileRelease?> fetchLatestRelease({String? preferredAbi}) async {
    fetchCalls += 1;
    if (fetchError != null) throw fetchError!;
    return latest;
  }

  @override
  Future<String> downloadAndVerifyApk({
    required MobileRelease release,
    required MobileReleaseArtifact artifact,
    required void Function(int received, int total) onProgress,
    required void Function() onVerifying,
    CancelToken? cancelToken,
  }) async {
    onProgress(artifact.sizeBytes ~/ 2, artifact.sizeBytes);
    onVerifying();
    if (downloadError != null) throw downloadError!;
    return downloadedPath;
  }

  @override
  Future<void> cleanupStaleApks({int? currentVersionCode}) async {
    cleanupCalls += 1;
  }
}

MobileRelease _newerRelease() {
  const artifact = MobileReleaseArtifact(
    id: 'art-1',
    abi: 'arm64-v8a',
    fileName: 'ridge-v1.1.0-arm64-v8a.apk',
    sizeBytes: 32 * 1024 * 1024,
    sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    downloadUrl: '/mobile/releases/rel-2/artifacts/art-1/download',
  );
  return MobileRelease(
    id: 'rel-2',
    platform: 'android',
    versionName: '1.1.0',
    versionCode: 2,
    changelog: '- Offline caching improvements',
    publishedAt: DateTime.utc(2026, 12, 9),
    artifacts: const [artifact],
    recommendedArtifact: artifact,
  );
}

AuthState _onlineAuthState() => const AuthState(
  status: AuthStatus.authenticated,
  connectionMode: ConnectionMode.online,
);

AuthState _offlineAuthState() => const AuthState(
  status: AuthStatus.authenticated,
  connectionMode: ConnectionMode.offlineCached,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'detects newer release, downloads, verifies, and launches installer',
    () async {
      final platform = _FakePlatform(canInstall: true);
      final repo = _FakeReleasesRepository()..latest = _newerRelease();

      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(_onlineAuthState()),
          ),
          appUpdaterPlatformProvider.overrideWithValue(platform),
          releasesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(updateControllerProvider.notifier);
      await notifier.checkForUpdates(force: true);

      var state = container.read(updateControllerProvider);
      expect(state.status, UpdateStatus.available);
      expect(state.hasAvailableUpdate, isTrue);
      expect(state.selectedArtifact?.abi, 'arm64-v8a');

      await notifier.downloadAndInstall();

      state = container.read(updateControllerProvider);
      expect(state.status, UpdateStatus.readyToInstall);
      expect(platform.installedPaths, [repo.downloadedPath]);
    },
  );

  test(
    'requests install permission and resumes installation on foreground return',
    () async {
      final platform = _FakePlatform(canInstall: false);
      final repo = _FakeReleasesRepository()..latest = _newerRelease();

      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(_onlineAuthState()),
          ),
          appUpdaterPlatformProvider.overrideWithValue(platform),
          releasesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(updateControllerProvider.notifier);
      await notifier.checkForUpdates(force: true);
      await notifier.downloadAndInstall();

      expect(
        container.read(updateControllerProvider).status,
        UpdateStatus.permissionRequired,
      );
      expect(platform.installedPaths, isEmpty);

      await notifier.openInstallPermissionSettings();
      expect(platform.openSettingsCalls, 1);

      // Simulate user enabling permission in Android Settings and returning to Ridge.
      platform.canInstall = true;
      await notifier.onAppResumed();

      expect(
        container.read(updateControllerProvider).status,
        UpdateStatus.readyToInstall,
      );
      expect(platform.installedPaths, [repo.downloadedPath]);
    },
  );

  test('reports SHA-256 mismatch error without launching installer', () async {
    final platform = _FakePlatform(canInstall: true);
    final repo = _FakeReleasesRepository()
      ..latest = _newerRelease()
      ..downloadError = const ApkChecksumMismatchException();

    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(
          () => _FakeAuthController(_onlineAuthState()),
        ),
        appUpdaterPlatformProvider.overrideWithValue(platform),
        releasesRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(updateControllerProvider.notifier);
    await notifier.checkForUpdates(force: true);
    await notifier.downloadAndInstall();

    final state = container.read(updateControllerProvider);
    expect(state.status, UpdateStatus.error);
    expect(state.message, contains('SHA-256'));
    expect(platform.installedPaths, isEmpty);
  });

  test(
    'background check is silent when offline and throttled when online',
    () async {
      final platform = _FakePlatform();
      final repo = _FakeReleasesRepository()..latest = _newerRelease();

      final offlineContainer = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(_offlineAuthState()),
          ),
          appUpdaterPlatformProvider.overrideWithValue(platform),
          releasesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(offlineContainer.dispose);

      await offlineContainer
          .read(updateControllerProvider.notifier)
          .checkForUpdates(force: false);
      expect(repo.fetchCalls, 0);
      expect(
        offlineContainer.read(updateControllerProvider).status,
        UpdateStatus.idle,
      );

      // Online check runs once, then second unforced check within 6h is throttled.
      final onlineContainer = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(_onlineAuthState()),
          ),
          appUpdaterPlatformProvider.overrideWithValue(platform),
          releasesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(onlineContainer.dispose);

      final notifier = onlineContainer.read(updateControllerProvider.notifier);
      await notifier.checkForUpdates(force: false);
      expect(repo.fetchCalls, 1);

      await notifier.checkForUpdates(force: false);
      expect(repo.fetchCalls, 1);

      // Network failure on forced check surfaces friendly Polish error.
      repo.fetchError = const NetworkApiError(message: 'Offline');
      await notifier.checkForUpdates(force: true);
      expect(
        onlineContainer.read(updateControllerProvider).status,
        UpdateStatus.error,
      );
    },
  );
}
