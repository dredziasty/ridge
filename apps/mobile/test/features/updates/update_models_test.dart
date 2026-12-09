import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/updates/model/update_models.dart';
import 'package:ridge_mobile/shared/platform/app_updater_platform.dart';

MobileReleaseArtifact _artifact(String abi) {
  return MobileReleaseArtifact(
    id: 'art-$abi',
    abi: abi,
    fileName: 'ridge-v1.1.0-$abi.apk',
    sizeBytes: 34 * 1024 * 1024,
    sha256: 'a' * 64,
    downloadUrl: '/mobile/releases/rel-1/artifacts/art-$abi/download',
  );
}

MobileRelease _release(int versionCode, List<MobileReleaseArtifact> artifacts) {
  return MobileRelease(
    id: 'rel-$versionCode',
    platform: 'android',
    versionName: '1.$versionCode.0',
    versionCode: versionCode,
    changelog: 'Test changelog',
    publishedAt: DateTime.utc(2026, 12, 9),
    artifacts: artifacts,
    recommendedArtifact: artifacts.isNotEmpty ? artifacts.first : null,
  );
}

void main() {
  group('isNewerRelease', () {
    const installed = InstalledAppInfo(
      versionName: '1.0.0',
      versionCode: 2,
      supportedAbis: ['arm64-v8a'],
    );

    test('compares strictly by integer versionCode', () {
      expect(
        isNewerRelease(_release(3, [_artifact('arm64-v8a')]), installed),
        isTrue,
      );
      expect(
        isNewerRelease(_release(2, [_artifact('arm64-v8a')]), installed),
        isFalse,
      );
      expect(
        isNewerRelease(_release(1, [_artifact('arm64-v8a')]), installed),
        isFalse,
      );
    });
  });

  group('selectBestArtifact', () {
    test('prefers first matching supported ABI in priority order', () {
      final arm64 = _artifact('arm64-v8a');
      final arm32 = _artifact('armeabi-v7a');
      final universal = _artifact('universal');
      final release = _release(2, [arm32, universal, arm64]);

      final picked = selectBestArtifact(release, ['arm64-v8a', 'armeabi-v7a']);
      expect(picked?.abi, 'arm64-v8a');
    });

    test('falls back to universal when exact ABI is unavailable', () {
      final arm64 = _artifact('arm64-v8a');
      final universal = _artifact('universal');
      final release = _release(2, [arm64, universal]);

      final picked = selectBestArtifact(release, ['armeabi-v7a']);
      expect(picked?.abi, 'universal');
    });

    test('returns null when no artifact matches device ABIs', () {
      final arm64 = _artifact('arm64-v8a');
      final release = _release(2, [arm64]);

      expect(selectBestArtifact(release, ['x86_64']), isNull);
    });

    test(
      'returns recommended or first artifact when device ABI list is empty',
      () {
        final arm64 = _artifact('arm64-v8a');
        final release = _release(2, [arm64]);

        expect(selectBestArtifact(release, const []), arm64);
      },
    );
  });

  group('formatUpdateSize', () {
    test('formats bytes, KB, and MB cleanly', () {
      expect(formatUpdateSize(0), '0 B');
      expect(formatUpdateSize(512), '512 B');
      expect(formatUpdateSize(2048), '2.0 KB');
      expect(formatUpdateSize(34 * 1024 * 1024), '34.0 MB');
    });
  });
}
