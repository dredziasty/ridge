import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart';

import '../geo/corridor_builder.dart';

/// Incremental progress update reported while downloading a single corridor box region.
@immutable
class OfflineBoxProgress {
  const OfflineBoxProgress({
    required this.regionId,
    required this.completedTiles,
    required this.requiredTiles,
    required this.completedBytes,
    required this.complete,
    this.progress,
  });

  final int regionId;
  final int completedTiles;
  final int requiredTiles;
  final int completedBytes;
  final bool complete;
  final double? progress;
}

/// Platform abstraction over MapLibre `OfflineManager` and persisted offline style JSON files.
abstract interface class OfflineMapAdapter {
  bool get isSupported;

  /// Persists a MapLibre Style Spec v8 JSON document and returns its `file://` URL.
  Future<String> writeStyleFile({
    required String packId,
    required String styleJson,
  });

  /// Deletes a previously written offline style JSON file if present.
  Future<void> deleteStyleFile(String packId);

  /// Creates and downloads a single MapLibre tile-pyramid region for [box].
  Stream<OfflineBoxProgress> downloadBoxRegion({
    required String styleUrl,
    required CorridorBox box,
    required double minZoom,
    required double maxZoom,
    Map<String, Object?> metadata = const <String, Object?>{},
  });

  Future<void> deleteRegion(int regionId);

  Future<List<int>> listRegionIds();

  Future<void> clearAmbientCache();

  Future<void> packDatabase();

  void dispose();
}

/// Safely removes all MapLibre region IDs plus the pack's local style file.
Future<void> cleanupOfflinePackFiles(
  OfflineMapAdapter adapter, {
  required String packId,
  required List<int> regionIds,
}) async {
  for (final id in regionIds) {
    try {
      await adapter.deleteRegion(id);
    } catch (_) {}
  }
  await adapter.deleteStyleFile(packId);
}

/// Decodes a JSON integer array of MapLibre region IDs cleanly.
List<int> parseRegionIdsJson(Object? decoded) {
  if (decoded is! List<dynamic>) return const <int>[];
  return [
    for (final item in decoded)
      if (item is num) item.toInt(),
  ];
}

final offlineMapAdapterProvider = Provider<OfflineMapAdapter>((ref) {
  final adapter = MapLibreOfflineMapAdapter();
  ref.onDispose(adapter.dispose);
  return adapter;
});

/// Production `OfflineMapAdapter` backed by `maplibre`'s native `OfflineManager`.
/// Serves generated Style Spec v8 JSON over a loopback-only HTTP server because
/// MapLibre Native's `OfflineDownload` fetches `styleUrl` via `OnlineFileSource` (HTTP/HTTPS).
class MapLibreOfflineMapAdapter implements OfflineMapAdapter {
  Future<OfflineManager>? _managerFuture;
  OfflineManager? _manager;
  HttpServer? _styleServer;
  final Map<String, String> _servedStyles = <String, String>{};
  bool _disposed = false;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (Platform.isAndroid || Platform.isIOS) &&
      OfflineManager.isSupported;

  Future<OfflineManager> _ensureManager() async {
    if (_disposed) {
      throw StateError('OfflineMapAdapter has been disposed.');
    }
    if (_manager != null) return _manager!;
    final future = _managerFuture ??= OfflineManager.createInstance();
    try {
      final created = await future;
      _manager = created;
      return created;
    } catch (_) {
      _managerFuture = null;
      rethrow;
    }
  }

  Future<HttpServer> _ensureStyleServer() async {
    if (_disposed) {
      throw StateError('OfflineMapAdapter has been disposed.');
    }
    final existing = _styleServer;
    if (existing != null) return existing;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _styleServer = server;
    unawaited(_serveStyleRequests(server));
    return server;
  }

  Future<void> _serveStyleRequests(HttpServer server) async {
    await for (final req in server) {
      try {
        final key = req.uri.pathSegments.isNotEmpty
            ? req.uri.pathSegments.last
            : '';
        final body = _servedStyles[key];
        if (req.method == 'GET' && body != null) {
          final bytes = utf8.encode(body);
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.set(
              HttpHeaders.contentTypeHeader,
              'application/json; charset=utf-8',
            )
            ..headers.set(
              HttpHeaders.cacheControlHeader,
              'private, max-age=31536000',
            )
            ..contentLength = bytes.length
            ..add(bytes);
        } else {
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      } catch (_) {}
    }
  }

  String _safeFileName(String packId) {
    final sanitized = packId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '$sanitized.json';
  }

  @override
  Future<String> writeStyleFile({
    required String packId,
    required String styleJson,
  }) async {
    final server = await _ensureStyleServer();
    final key = _safeFileName(packId);
    _servedStyles[key] = styleJson;
    return 'http://127.0.0.1:${server.port}/offline-styles/$key';
  }

  @override
  Future<void> deleteStyleFile(String packId) async {
    _servedStyles.remove(_safeFileName(packId));
    if (_servedStyles.isEmpty && _styleServer != null) {
      final server = _styleServer;
      _styleServer = null;
      await server?.close(force: true);
    }
  }

  @override
  Stream<OfflineBoxProgress> downloadBoxRegion({
    required String styleUrl,
    required CorridorBox box,
    required double minZoom,
    required double maxZoom,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) async* {
    final manager = await _ensureManager();
    final definition = OfflineTilePyramidRegionDefinition(
      bounds: GeoBox(
        west: box.west,
        south: box.south,
        east: box.east,
        north: box.north,
      ),
      styleUrl: styleUrl,
      minZoom: minZoom,
      maxZoom: maxZoom,
      pixelRatio: 1.0,
    );

    await for (final event in manager.downloadRegion(
      definition: definition,
      metadata: metadata,
    )) {
      final status = event.status;
      yield OfflineBoxProgress(
        regionId: event.region.id,
        completedTiles: status.completedTileCount,
        requiredTiles: status.requiredTileCount,
        completedBytes: status.completedResourceSize,
        complete: status.complete,
        progress: status.progress,
      );
    }
  }

  @override
  Future<void> deleteRegion(int regionId) async {
    if (!isSupported) return;
    final manager = await _ensureManager();
    await manager.deleteRegion(regionId: regionId);
  }

  @override
  Future<List<int>> listRegionIds() async {
    if (!isSupported) return const <int>[];
    final manager = await _ensureManager();
    final regions = await manager.listOfflineRegions();
    return regions.map((r) => r.id).toList(growable: false);
  }

  @override
  Future<void> clearAmbientCache() async {
    if (!isSupported) return;
    final manager = await _ensureManager();
    await manager.clearAmbientCache();
  }

  @override
  Future<void> packDatabase() async {
    if (!isSupported) return;
    final manager = await _ensureManager();
    await manager.packDatabase();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _servedStyles.clear();
    final server = _styleServer;
    _styleServer = null;
    if (server != null) unawaited(server.close(force: true));
    _manager?.dispose();
    _manager = null;
    _managerFuture = null;
  }
}
