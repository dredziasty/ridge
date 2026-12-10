import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/photos_dao.dart';
import '../../../shared/db/daos/recordings_dao.dart';
import '../../../shared/geo/gpx_codec.dart';
import '../../../shared/platform/gpx_file_adapter.dart';
import '../../../shared/platform/photo_picker_adapter.dart';
import '../../../shared/platform/recorder_contract.dart';
import '../../routes/model/route_models.dart';
import '../model/recording_models.dart';
import 'route_upload_queue.dart';

final recordingDraftActionsProvider = Provider<RecordingDraftActions>((ref) {
  return RecordingDraftActions(
    recordingsDao: ref.watch(recordingsDaoProvider),
    uploadQueue: ref.watch(routeUploadQueueProvider),
    gpxFileAdapter: ref.watch(gpxFileAdapterProvider),
    photosDao: ref.watch(photosDaoProvider),
    photoPickerAdapter: ref.watch(photoPickerAdapterProvider),
  );
});

/// Encapsulates post-recording draft loading, GPX export, and server/offline-queue saving.
class RecordingDraftActions {
  const RecordingDraftActions({
    required RecordingsDao recordingsDao,
    required RouteUploadQueue uploadQueue,
    required GpxFileAdapter gpxFileAdapter,
    PhotosDao? photosDao,
    PhotoPickerAdapter? photoPickerAdapter,
  }) : _recordingsDao = recordingsDao,
       _uploadQueue = uploadQueue,
       _gpxFileAdapter = gpxFileAdapter,
       _photosDao = photosDao,
       _photoPickerAdapter = photoPickerAdapter;

  final RecordingsDao _recordingsDao;
  final RouteUploadQueue _uploadQueue;
  final GpxFileAdapter _gpxFileAdapter;
  final PhotosDao? _photosDao;
  final PhotoPickerAdapter? _photoPickerAdapter;

  Future<List<RecordedTrackPoint>> loadSessionPoints(String sessionId) async {
    final rows = await _recordingsDao.listPoints(sessionId);
    return mapPointRows(rows);
  }

  List<RecordedTrackPoint> mapPointRows(List<RecordedPoint> rows) {
    return rows
        .map(
          (r) => RecordedTrackPoint(
            seq: r.seq,
            lat: r.lat,
            lon: r.lon,
            ele: r.ele,
            accuracyM: r.accuracyM,
            timestampSec: r.timestampSec,
          ),
        )
        .toList(growable: false);
  }

  Future<RouteUploadOutcome> saveDraft({
    required FinishedRecordingDraft draft,
    required String name,
    required List<String> tags,
    required String? tripDate,
    required bool excludeFromStats,
  }) {
    final coords = draft.points.map((p) => p.coord).toList(growable: false);
    final timestamps = draft.points
        .map<int?>((p) => p.timestampSec)
        .toList(growable: false);
    final payload = RouteUploadQueue.buildGpxCreatePayload(
      name: name,
      coords: coords,
      distanceKm: draft.distanceKm,
      trackTimestamps: timestamps,
      tags: tags,
      tripDate: tripDate,
    );
    return _uploadQueue.submitOrEnqueue(
      request: payload,
      excludeFromStats: excludeFromStats,
      sessionId: draft.sessionId,
    );
  }

  Future<void> exportDraftAsGpx({
    required FinishedRecordingDraft draft,
    required String name,
  }) {
    final xml = GpxCodec.serialize(
      name: name,
      coords: draft.points.map((p) => p.coord).toList(growable: false),
      pointElevations: draft.points.map((p) => p.ele).toList(growable: false),
      trackTimestamps: draft.points
          .map<int?>((p) => p.timestampSec)
          .toList(growable: false),
    );
    return _gpxFileAdapter.exportAndShareGpx(
      fileName: GpxCodec.sanitizeFilename(name),
      gpxXml: xml,
    );
  }

  Future<void> discardDraft(String sessionId) async {
    final removedPhotos = await _photosDao?.deletePendingForRecording(
      sessionId,
    );
    if (removedPhotos != null && _photoPickerAdapter != null) {
      for (final row in removedPhotos) {
        await _photoPickerAdapter.deleteLocalFile(row.localFilePath);
      }
    }
    await _recordingsDao.deleteSession(sessionId);
  }

  Future<void> persistPointEvent(RecorderPointEvent event) =>
      _recordingsDao.appendPoint(
        sessionId: event.sessionId,
        seq: event.point.seq,
        lat: event.point.lat,
        lon: event.point.lon,
        ele: event.point.ele,
        accuracyM: event.point.accuracyM,
        timestampSec: event.point.timestampSec,
        elapsedSec: event.elapsedSec,
        distanceM: event.distanceM,
        ascentM: event.ascentM,
      );

  Future<void> createSession({
    required String id,
    required RecordingPreset preset,
    required DateTime startedAt,
  }) => _recordingsDao.createSession(
    id: id,
    preset: preset.wireValue,
    startedAt: startedAt,
  );

  Future<void> updateSessionProgress({
    required String sessionId,
    String? status,
    int? elapsedSec,
    double? distanceM,
    double? ascentM,
  }) => _recordingsDao.updateSessionProgress(
    sessionId: sessionId,
    status: status,
    elapsedSec: elapsedSec,
    distanceM: distanceM,
    ascentM: ascentM,
  );

  Future<
    ({
      RecoveredRecordingSession session,
      bool isPaused,
      List<RecordedTrackPoint> points,
    })?
  >
  loadUnfinishedSessionBundle({required bool loadPoints}) async {
    final row = await _recordingsDao.findUnfinishedSession();
    if (row == null) return null;
    final session = RecoveredRecordingSession(
      sessionId: row.id,
      preset: parseRecordingPreset(row.preset),
      startedAt: row.startedAt,
      elapsedSec: row.elapsedSec,
      distanceM: row.distanceM,
      ascentM: row.ascentM,
      pointCount: row.pointCount,
    );
    final pts = loadPoints
        ? await loadSessionPoints(row.id)
        : const <RecordedTrackPoint>[];
    return (session: session, isPaused: row.status == 'paused', points: pts);
  }

  Future<List<RouteSummary>> flushPendingUploads() =>
      _uploadQueue.flushPending();
}
