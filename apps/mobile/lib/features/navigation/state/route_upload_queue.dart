import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/db/daos/photos_dao.dart';
import '../../../shared/db/daos/recordings_dao.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/geo/distance.dart';
import '../../routes/api/routes_api.dart';
import '../../routes/model/route_models.dart';
import '../../routes/state/route_cache_mapper.dart';

/// Outcome of submitting a recorded hike or imported GPX track.
@immutable
class RouteUploadOutcome {
  const RouteUploadOutcome({
    required this.uploadedImmediately,
    this.createdRoute,
    this.queuedUploadId,
  });

  final bool uploadedImmediately;
  final RouteSummary? createdRoute;
  final String? queuedUploadId;
}

final routeUploadQueueProvider = Provider<RouteUploadQueue>((ref) {
  return RouteUploadQueue(
    routesApi: ref.watch(routesApiProvider),
    recordingsDao: ref.watch(recordingsDaoProvider),
    routesDao: ref.watch(routesDaoProvider),
    photosDao: ref.watch(photosDaoProvider),
  );
});

/// Handles creating routes via `POST /routes` (`source: "gpx"`, `elevation_profile: null`)
/// with automatic offline persistence in `pending_route_uploads` and retry flushing.
class RouteUploadQueue {
  RouteUploadQueue({
    required RoutesApi routesApi,
    required RecordingsDao recordingsDao,
    required RoutesDao routesDao,
    PhotosDao? photosDao,
  }) : _routesApi = routesApi,
       _recordingsDao = recordingsDao,
       _routesDao = routesDao,
       _photosDao = photosDao;

  final RoutesApi _routesApi;
  final RecordingsDao _recordingsDao;
  final RoutesDao _routesDao;
  final PhotosDao? _photosDao;
  final Random _random = Random.secure();

  /// Builds the server-authoritative `POST /routes` payload (always `source: "gpx"`
  /// and `elevation_profile: null` so `apps/server` computes DEM elevation & SVG thumbnail).
  static CreateRouteRequestDto buildGpxCreatePayload({
    required String name,
    required List<GeoCoord> coords,
    required double distanceKm,
    List<int?>? trackTimestamps,
    List<String> tags = const <String>[],
    String? tripDate,
  }) {
    final waypoints = coords.length >= 2
        ? <GeoCoord>[coords.first, coords.last]
        : coords;
    return CreateRouteRequestDto(
      name: name.trim(),
      distanceKm: distanceKm,
      waypoints: waypoints,
      routeCoords: coords,
      elevationProfile: null,
      source: 'gpx',
      trackTimestamps: trackTimestamps,
      tags: tags,
      plannedForPrint: false,
      tripDate: tripDate,
    );
  }

  /// Submits immediately when online, or persists to SQLite `pending_route_uploads` when offline.
  Future<RouteUploadOutcome> submitOrEnqueue({
    required CreateRouteRequestDto request,
    required bool excludeFromStats,
    String? sessionId,
  }) async {
    final uploadId = _generateId('upl');
    await _recordingsDao.enqueueUpload(
      id: uploadId,
      sessionId: sessionId,
      name: request.name,
      distanceKm: request.distanceKm,
      payloadJson: jsonEncode(request.toJson()),
      excludeFromStats: excludeFromStats,
    );

    try {
      final created = await _sendAndFinalize(
        uploadId: uploadId,
        sessionId: sessionId,
        payload: request.toJson(),
        excludeFromStats: excludeFromStats,
      );
      return RouteUploadOutcome(
        uploadedImmediately: true,
        createdRoute: created,
      );
    } on NetworkApiError catch (err) {
      await _recordingsDao.markUploadAttempt(
        id: uploadId,
        status: 'pending',
        attempts: 1,
        lastError: err.userMessage,
      );
      return RouteUploadOutcome(
        uploadedImmediately: false,
        queuedUploadId: uploadId,
      );
    } on ServerApiError catch (err) {
      await _recordingsDao.markUploadAttempt(
        id: uploadId,
        status: 'pending',
        attempts: 1,
        lastError: err.userMessage,
      );
      return RouteUploadOutcome(
        uploadedImmediately: false,
        queuedUploadId: uploadId,
      );
    }
  }

  /// Flushes all queued offline route uploads in FIFO order.
  Future<List<RouteSummary>> flushPending() async {
    final pending = await _recordingsDao.listPendingUploads();
    if (pending.isEmpty) return const <RouteSummary>[];

    final uploaded = <RouteSummary>[];
    for (final entry in pending) {
      try {
        final decoded = jsonDecode(entry.payloadJson);
        if (decoded is! Map<String, dynamic>) {
          await _recordingsDao.deleteUpload(entry.id);
          continue;
        }
        await _recordingsDao.markUploadAttempt(
          id: entry.id,
          status: 'uploading',
          attempts: entry.attempts + 1,
        );
        final created = await _sendAndFinalize(
          uploadId: entry.id,
          sessionId: entry.sessionId,
          payload: decoded,
          excludeFromStats: entry.excludeFromStats,
        );
        uploaded.add(created);
      } on ApiError catch (err) {
        final nextStatus = err is ClientApiError ? 'failed' : 'pending';
        await _recordingsDao.markUploadAttempt(
          id: entry.id,
          status: nextStatus,
          attempts: entry.attempts + 1,
          lastError: err.userMessage,
        );
        if (err is NetworkApiError || err is UnauthorizedApiError) {
          break;
        }
      } catch (_) {
        await _recordingsDao.markUploadAttempt(
          id: entry.id,
          status: 'pending',
          attempts: entry.attempts + 1,
        );
        break;
      }
    }
    return uploaded;
  }

  Future<RouteSummary> _sendAndFinalize({
    required String uploadId,
    required String? sessionId,
    required Map<String, dynamic> payload,
    required bool excludeFromStats,
  }) async {
    var created = await _routesApi.createRouteFromRawPayload(payload);
    if (excludeFromStats) {
      try {
        created = await _routesApi.setRouteStatsExclusion(
          created.id,
          excludeFromStats: true,
        );
      } catch (_) {
        // Keep the uploaded route even if the secondary stats toggle fails transiently.
      }
    }
    await _routesDao.upsertRouteSummary(routeSummaryToCompanion(created, 0));
    await _recordingsDao.deleteUpload(uploadId);
    if (sessionId != null && sessionId.isNotEmpty) {
      await _photosDao?.bindRecordingPhotosToRoute(
        localRecordingId: sessionId,
        routeId: created.id,
      );
      await _recordingsDao.deleteSession(sessionId);
    }
    return created;
  }

  String _generateId(String prefix) {
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rand = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    return '${prefix}_${ts}_$rand';
  }
}
