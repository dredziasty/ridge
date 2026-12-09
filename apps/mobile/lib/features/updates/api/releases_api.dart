import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../model/update_models.dart';

class ApkChecksumMismatchException implements Exception {
  const ApkChecksumMismatchException();
}

class ApkDownloadCancelledException implements Exception {
  const ApkDownloadCancelledException();
}

class _MobileReleaseArtifactDto {
  const _MobileReleaseArtifactDto({
    required this.id,
    required this.abi,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadUrl,
  });

  factory _MobileReleaseArtifactDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final abi = json['abi'];
    final fileName = json['file_name'];
    final sizeBytes = json['size_bytes'];
    final sha256 = json['sha256'];
    final downloadUrl = json['download_url'];

    if (id is! String ||
        abi is! String ||
        fileName is! String ||
        sizeBytes is! num ||
        sha256 is! String ||
        downloadUrl is! String) {
      throw const InvalidResponseApiError(
        message: 'Malformed mobile release artifact DTO',
      );
    }

    return _MobileReleaseArtifactDto(
      id: id,
      abi: abi,
      fileName: fileName,
      sizeBytes: sizeBytes.toInt(),
      sha256: sha256.toLowerCase(),
      downloadUrl: downloadUrl,
    );
  }

  final String id;
  final String abi;
  final String fileName;
  final int sizeBytes;
  final String sha256;
  final String downloadUrl;

  MobileReleaseArtifact toDomain() => MobileReleaseArtifact(
    id: id,
    abi: abi,
    fileName: fileName,
    sizeBytes: sizeBytes,
    sha256: sha256,
    downloadUrl: downloadUrl,
  );
}

class _MobileReleaseDto {
  const _MobileReleaseDto({
    required this.id,
    required this.platform,
    required this.versionName,
    required this.versionCode,
    required this.changelog,
    required this.publishedAt,
    required this.artifacts,
    required this.recommendedArtifact,
  });

  factory _MobileReleaseDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final platform = json['platform'];
    final versionName = json['version_name'];
    final versionCode = json['version_code'];
    final changelog = json['changelog'];
    final publishedAtRaw = json['published_at'];
    final artifactsRaw = json['artifacts'];

    if (id is! String ||
        platform is! String ||
        versionName is! String ||
        versionCode is! num ||
        artifactsRaw is! List) {
      throw const InvalidResponseApiError(
        message: 'Malformed mobile release DTO',
      );
    }

    final artifacts = artifactsRaw
        .whereType<Map<Object?, Object?>>()
        .map(
          (m) =>
              _MobileReleaseArtifactDto.fromJson(Map<String, dynamic>.from(m)),
        )
        .toList();

    final recRaw = json['recommended_artifact'];
    final recommended = recRaw is Map<Object?, Object?>
        ? _MobileReleaseArtifactDto.fromJson(Map<String, dynamic>.from(recRaw))
        : null;

    return _MobileReleaseDto(
      id: id,
      platform: platform,
      versionName: versionName,
      versionCode: versionCode.toInt(),
      changelog: changelog is String ? changelog : '',
      publishedAt: publishedAtRaw is String
          ? DateTime.tryParse(publishedAtRaw)
          : null,
      artifacts: artifacts,
      recommendedArtifact: recommended,
    );
  }

  final String id;
  final String platform;
  final String versionName;
  final int versionCode;
  final String changelog;
  final DateTime? publishedAt;
  final List<_MobileReleaseArtifactDto> artifacts;
  final _MobileReleaseArtifactDto? recommendedArtifact;

  MobileRelease toDomain() => MobileRelease(
    id: id,
    platform: platform,
    versionName: versionName,
    versionCode: versionCode,
    changelog: changelog,
    publishedAt: publishedAt,
    artifacts: artifacts.map((a) => a.toDomain()).toList(),
    recommendedArtifact: recommendedArtifact?.toDomain(),
  );
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

/// Computes lowercase SHA-256 hex digest of [file] in streaming chunks.
Future<String> computeFileSha256(File file) async {
  final sink = _DigestSink();
  final byteSink = sha256.startChunkedConversion(sink);
  await for (final chunk in file.openRead()) {
    byteSink.add(chunk);
  }
  byteSink.close();
  final digest = sink.value;
  if (digest == null) {
    throw StateError('SHA-256 digest was not produced');
  }
  return digest.toString().toLowerCase();
}

abstract class ReleasesRepository {
  Future<MobileRelease?> fetchLatestRelease({String? preferredAbi});

  Future<String> downloadAndVerifyApk({
    required MobileRelease release,
    required MobileReleaseArtifact artifact,
    required void Function(int received, int total) onProgress,
    required void Function() onVerifying,
    CancelToken? cancelToken,
  });

  Future<void> cleanupStaleApks({int? currentVersionCode});
}

class RidgeReleasesRepository implements ReleasesRepository {
  RidgeReleasesRepository(
    this._client, {
    Future<Directory> Function()? cacheDirectoryProvider,
  }) : _cacheDirectoryProvider =
           cacheDirectoryProvider ?? getTemporaryDirectory;

  final RidgeApiClient _client;
  final Future<Directory> Function() _cacheDirectoryProvider;

  @override
  Future<MobileRelease?> fetchLatestRelease({String? preferredAbi}) async {
    final json = await _client.getJson(
      '/mobile/releases/latest',
      queryParameters: <String, Object?>{
        'platform': 'android',
        if (preferredAbi != null && preferredAbi.isNotEmpty)
          'abi': preferredAbi,
      },
      notifyUnauthorized: false,
    );
    final latestRaw = json['latest'];
    if (latestRaw == null) return null;
    if (latestRaw is! Map<Object?, Object?>) {
      throw const InvalidResponseApiError(
        message: 'Unexpected latest mobile release payload',
      );
    }
    return _MobileReleaseDto.fromJson(
      Map<String, dynamic>.from(latestRaw),
    ).toDomain();
  }

  @override
  Future<String> downloadAndVerifyApk({
    required MobileRelease release,
    required MobileReleaseArtifact artifact,
    required void Function(int received, int total) onProgress,
    required void Function() onVerifying,
    CancelToken? cancelToken,
  }) async {
    final updatesDir = await _ensureUpdatesDir();
    final safeAbi = artifact.abi.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final finalFile = File(
      '${updatesDir.path}${Platform.pathSeparator}'
      'ridge-${release.versionCode}-$safeAbi.apk',
    );
    final partFile = File('${finalFile.path}.part');

    if (await finalFile.exists()) {
      final existingHash = await computeFileSha256(finalFile);
      if (existingHash == artifact.sha256.toLowerCase()) {
        return finalFile.path;
      }
      await _safeDelete(finalFile);
    }

    await _safeDelete(partFile);
    try {
      await _client.downloadFile(
        artifact.downloadUrl,
        partFile.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          onProgress(received, total > 0 ? total : artifact.sizeBytes);
        },
      );
    } on DioException catch (err) {
      await _safeDelete(partFile);
      if (CancelToken.isCancel(err)) {
        throw const ApkDownloadCancelledException();
      }
      throw mapDioException(err);
    }

    onVerifying();
    final actualSha = await computeFileSha256(partFile);
    if (actualSha != artifact.sha256.toLowerCase()) {
      await _safeDelete(partFile);
      throw const ApkChecksumMismatchException();
    }

    await _safeDelete(finalFile);
    await partFile.rename(finalFile.path);
    return finalFile.path;
  }

  @override
  Future<void> cleanupStaleApks({int? currentVersionCode}) async {
    try {
      final updatesDir = await _ensureUpdatesDir();
      if (!await updatesDir.exists()) return;
      await for (final entity in updatesDir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name.endsWith('.part')) {
          await _safeDelete(entity);
          continue;
        }
        if (currentVersionCode != null && name.endsWith('.apk')) {
          final match = RegExp(r'^ridge-(\d+)-').firstMatch(name);
          final cachedCode = int.tryParse(match?.group(1) ?? '');
          if (cachedCode == null || cachedCode <= currentVersionCode) {
            await _safeDelete(entity);
          }
        }
      }
    } catch (_) {
      // Cache cleanup is best-effort and must never disrupt startup.
    }
  }

  Future<Directory> _ensureUpdatesDir() async {
    final cacheRoot = await _cacheDirectoryProvider();
    final updatesDir = Directory(
      '${cacheRoot.path}${Platform.pathSeparator}updates',
    );
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    return updatesDir;
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}

final releasesRepositoryProvider = Provider<ReleasesRepository>((ref) {
  return RidgeReleasesRepository(ref.watch(apiClientProvider));
});
