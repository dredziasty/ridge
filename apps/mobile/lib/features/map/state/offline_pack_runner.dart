import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:maplibre/maplibre.dart'
    show
        OfflineResourceErrorReason,
        OfflineResourceException,
        OfflineTileCountLimitException;

import '../../../shared/db/app_database.dart';
import '../../../shared/geo/corridor_builder.dart';
import '../../../shared/platform/offline_map_adapter.dart';
import '../model/map_models.dart';
import '../model/offline_pack_models.dart';

/// Mutable cancellation handle shared between `OfflinePackManager` and box download runner.
class ActiveOfflineDownloadHandle {
  ActiveOfflineDownloadHandle({required this.packId, required this.routeId});

  final String packId;
  final String routeId;
  bool cancelled = false;
  StreamSubscription<OfflineBoxProgress>? activeSub;
  void Function()? abortActiveBox;

  Future<void> abort() async {
    cancelled = true;
    abortActiveBox?.call();
    abortActiveBox = null;
    await activeSub?.cancel();
    activeSub = null;
  }
}

/// Aggregated result across all corridor boxes for a single offline pack download.
class CorridorRunResult {
  const CorridorRunResult({
    required this.regionIds,
    required this.bytes,
    required this.tiles,
    this.failureMessage,
  });

  final List<int> regionIds;
  final int bytes;
  final int tiles;
  final String? failureMessage;
}

/// Runs sequential corridor box downloads, accumulating region IDs, sizes, and failure state.
Future<CorridorRunResult> runCorridorDownload({
  required OfflineMapAdapter adapter,
  required ActiveOfflineDownloadHandle handle,
  required String styleUrl,
  required CorridorEstimate estimate,
  required void Function(OfflineDownloadProgressState progress) onProgress,
}) async {
  final regionIds = <int>[];
  var totalBytes = 0;
  var totalTiles = 0;
  String? failureMessage;

  for (var i = 0; i < estimate.boxes.length; i++) {
    if (handle.cancelled) break;
    final boxResult = await downloadSingleCorridorBox(
      adapter: adapter,
      handle: handle,
      styleUrl: styleUrl,
      box: estimate.boxes[i],
      boxIndex: i,
      totalBoxes: estimate.boxes.length,
      estimate: estimate,
      priorBytes: totalBytes,
      priorTiles: totalTiles,
      metadata: <String, Object?>{
        'pack_id': handle.packId,
        'route_id': handle.routeId,
        'box_index': i,
      },
      onProgress: onProgress,
    );

    if (boxResult.regionId != null) {
      regionIds.add(boxResult.regionId!);
    }
    totalBytes += boxResult.bytes;
    totalTiles += boxResult.tiles;

    if (handle.cancelled) break;
    if (boxResult.errorMessage != null) {
      failureMessage = boxResult.errorMessage;
      break;
    }
  }

  return CorridorRunResult(
    regionIds: regionIds,
    bytes: totalBytes,
    tiles: totalTiles,
    failureMessage: failureMessage,
  );
}

/// Completion outcome for a single corridor box download.
class BoxDownloadResult {
  const BoxDownloadResult({
    required this.regionId,
    required this.bytes,
    required this.tiles,
    this.errorMessage,
  });

  final int? regionId;
  final int bytes;
  final int tiles;
  final String? errorMessage;
}

/// Streams a single corridor box download via [adapter], converting MapLibre events
/// into aggregate progress updates and clear Polish error copy.
Future<BoxDownloadResult> downloadSingleCorridorBox({
  required OfflineMapAdapter adapter,
  required ActiveOfflineDownloadHandle handle,
  required String styleUrl,
  required CorridorBox box,
  required int boxIndex,
  required int totalBoxes,
  required CorridorEstimate estimate,
  required int priorBytes,
  required int priorTiles,
  required Map<String, Object?> metadata,
  required void Function(OfflineDownloadProgressState progress) onProgress,
}) async {
  final completer = Completer<BoxDownloadResult>();
  int? regionId;
  var boxBytes = 0;
  var boxTiles = 0;
  var consecutiveErrors = 0;

  final stream = adapter.downloadBoxRegion(
    styleUrl: styleUrl,
    box: box,
    minZoom: estimate.minZoom.toDouble(),
    maxZoom: estimate.rasterMaxZoom.toDouble(),
    metadata: metadata,
  );

  final sub = stream.listen(
    (event) {
      regionId = event.regionId;
      boxBytes = event.completedBytes;
      boxTiles = event.completedTiles;
      consecutiveErrors = 0;

      final boxFrac = event.complete
          ? 1.0
          : (event.progress ??
                (event.requiredTiles > 0
                    ? (event.completedTiles / event.requiredTiles).clamp(
                        0.0,
                        1.0,
                      )
                    : 0.0));
      final overall = ((boxIndex + boxFrac) / totalBoxes).clamp(0.0, 1.0);

      onProgress(
        OfflineDownloadProgressState(
          packId: handle.packId,
          routeId: handle.routeId,
          completedBoxes: boxIndex + (event.complete ? 1 : 0),
          totalBoxes: totalBoxes,
          completedTiles: priorTiles + boxTiles,
          estimatedTotalTiles: estimate.totalTileCount,
          downloadedBytes: priorBytes + boxBytes,
          progress: overall,
          isCancelling: handle.cancelled,
        ),
      );
      if (event.complete && !completer.isCompleted) {
        completer.complete(
          BoxDownloadResult(
            regionId: regionId,
            bytes: boxBytes,
            tiles: boxTiles,
          ),
        );
      }
    },
    onError: (Object error, StackTrace _) {
      if (error is OfflineResourceException &&
          error.reason == OfflineResourceErrorReason.notFound &&
          boxTiles > 0) {
        return;
      }
      if (error is OfflineTileCountLimitException) {
        if (!completer.isCompleted) {
          completer.complete(
            BoxDownloadResult(
              regionId: regionId,
              bytes: boxBytes,
              tiles: boxTiles,
              errorMessage:
                  'Przekroczono limit kafelków (${error.limit}). Zmniejsz maksymalne zbliżenie.',
            ),
          );
        }
        return;
      }
      consecutiveErrors++;
      if (consecutiveErrors >= 5 || error is! OfflineResourceException) {
        if (!completer.isCompleted) {
          completer.complete(
            BoxDownloadResult(
              regionId: regionId,
              bytes: boxBytes,
              tiles: boxTiles,
              errorMessage:
                  'Przerwano pobieranie kafelków z powodu błędu połączenia.',
            ),
          );
        }
      }
    },
    onDone: () {
      if (!completer.isCompleted) {
        final emptyFailure = !handle.cancelled && boxTiles == 0 && boxBytes == 0
            ? 'Nie udało się pobrać kafelków mapy dla wybranego korytarza.'
            : null;
        completer.complete(
          BoxDownloadResult(
            regionId: regionId,
            bytes: boxBytes,
            tiles: boxTiles,
            errorMessage: emptyFailure,
          ),
        );
      }
    },
    cancelOnError: false,
  );

  handle.activeSub = sub;
  handle.abortActiveBox = () {
    if (!completer.isCompleted) {
      completer.complete(
        BoxDownloadResult(regionId: regionId, bytes: boxBytes, tiles: boxTiles),
      );
    }
  };
  try {
    return await completer.future;
  } finally {
    handle.abortActiveBox = null;
    await sub.cancel();
    if (identical(handle.activeSub, sub)) {
      handle.activeSub = null;
    }
  }
}

/// Maps a Drift `OfflinePack` row into an immutable [OfflinePackRecord].
OfflinePackRecord offlinePackFromRow(OfflinePack row) {
  return OfflinePackRecord(
    id: row.id,
    routeId: row.routeId,
    name: row.name,
    basemapId: row.basemapId,
    basemapName: row.basemapName,
    status: parseOfflinePackStatus(row.status),
    sizeBytes: row.sizeBytes,
    minZoom: row.minZoom,
    maxZoom: row.maxZoom,
    tileCount: row.tileCount,
    regionIds: decodeRegionIdsJson(row.regionIdsJson),
    boxes: decodeCorridorBoxesJson(row.boundsJson),
    downloadedAt: row.downloadedAt,
    errorMessage: row.errorMessage,
    updatedAt: row.updatedAt,
  );
}

/// Builds a Drift upsert companion for `offline_packs`.
OfflinePacksCompanion buildOfflinePackCompanion({
  required String packId,
  required String routeId,
  required String routeName,
  required BasemapProvider basemap,
  required CorridorEstimate estimate,
  required OfflinePackStatus status,
  required int sizeBytes,
  required int tileCount,
  required List<int> regionIds,
  DateTime? downloadedAt,
  String? errorMessage,
}) {
  return OfflinePacksCompanion.insert(
    id: packId,
    routeId: Value(routeId),
    name: routeName,
    basemapId: basemap.id,
    basemapName: Value(basemap.name),
    status: Value(status.wireValue),
    sizeBytes: Value(sizeBytes),
    minZoom: Value(estimate.minZoom),
    maxZoom: Value(estimate.rasterMaxZoom),
    tileCount: Value(tileCount),
    regionIdsJson: Value(jsonEncode(regionIds)),
    boundsJson: encodeCorridorBoxesJson(estimate.boxes),
    downloadedAt: Value(downloadedAt),
    errorMessage: Value(errorMessage),
    updatedAt: Value(DateTime.now().toUtc()),
  );
}

List<int> decodeRegionIdsJson(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List<dynamic>) {
      return decoded.whereType<num>().map((n) => n.toInt()).toList();
    }
  } catch (_) {}
  return const <int>[];
}
