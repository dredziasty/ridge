import '../../../shared/api/api_error.dart';
import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/photos_dao.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/platform/photo_picker_adapter.dart';
import '../api/photos_api.dart';
import '../model/photo_models.dart';
import 'photo_queue_state.dart';

/// Outcome of attempting to upload a single queued photo row.
enum PhotoUploadStepOutcome { uploaded, skipped, stopBatch }

/// Returns whether a persisted queue [row] is eligible to upload on this pass.
bool isPendingPhotoRowEligible(
  PendingPhotoUpload row, {
  required bool force,
  required DateTime now,
}) {
  final routeId = row.routeId;
  if (routeId == null || routeId.isEmpty) return false;
  if (!force && row.status == 'failed') return false;
  if (!force && row.nextRetryAt != null && row.nextRetryAt!.isAfter(now)) {
    return false;
  }
  return true;
}

/// Persists picked local photos into SQLite and returns their domain queue items.
Future<List<PendingPhotoUploadItem>> persistPendingPhotoBatch({
  required List<PickedPhotoFile> files,
  required PhotosDao photosDao,
  required String Function() generateId,
  String? routeId,
  String? localRecordingId,
  double? lon,
  double? lat,
  DateTime? takenAt,
}) async {
  if (files.isEmpty) return const <PendingPhotoUploadItem>[];
  final tzOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
  final created = <PendingPhotoUploadItem>[];

  for (final file in files) {
    final now = (takenAt ?? DateTime.now()).toUtc();
    final id = generateId();
    await photosDao.enqueuePhoto(
      id: id,
      localFilePath: file.localPath,
      originalFilename: file.filename,
      routeId: routeId,
      localRecordingId: localRecordingId,
      lon: lon,
      lat: lat,
      tzOffsetMinutes: tzOffsetMinutes,
      takenAt: now.toIso8601String(),
    );
    created.add(
      PendingPhotoUploadItem(
        id: id,
        localFilePath: file.localPath,
        originalFilename: file.filename,
        routeId: routeId,
        localRecordingId: localRecordingId,
        lon: lon,
        lat: lat,
        tzOffsetMinutes: tzOffsetMinutes,
        takenAt: now.toIso8601String(),
        status: PendingPhotoStatus.queued,
        attempts: 0,
        createdAt: now,
      ),
    );
  }
  return created;
}

/// Uploads a batch of eligible [rows] sequentially, re-verifying each row exists in SQLite
/// immediately before sending so cancelled or already-deleted rows are never uploaded.
Future<({int uploadedCount, bool stoppedBatch})> uploadEligiblePhotoBatch({
  required List<PendingPhotoUpload> rows,
  required bool Function() isMounted,
  required PhotosDao photosDao,
  required RoutesDao routesDao,
  required PhotosApi photosApi,
  required PhotoPickerAdapter pickerAdapter,
  required void Function(String id, double progress) onProgress,
  required void Function(String id) onClearProgress,
  required void Function(String localId, RoutePhoto uploaded) onUploaded,
}) async {
  var uploadedCount = 0;
  var stoppedBatch = false;

  for (final row in rows) {
    if (!isMounted()) break;
    final current = await photosDao.getPendingById(row.id);
    if (current == null || !isMounted()) continue;
    final routeId = current.routeId;
    if (routeId == null || routeId.isEmpty) continue;

    final res = await uploadQueuedPhotoRow(
      row: current,
      routeId: routeId,
      photosDao: photosDao,
      routesDao: routesDao,
      photosApi: photosApi,
      pickerAdapter: pickerAdapter,
      onProgress: (p) => onProgress(current.id, p),
      onClearProgress: () => onClearProgress(current.id),
    );
    if (res.outcome == PhotoUploadStepOutcome.uploaded &&
        res.uploaded != null) {
      uploadedCount++;
      onUploaded(current.id, res.uploaded!);
    } else if (res.outcome == PhotoUploadStepOutcome.stopBatch) {
      stoppedBatch = true;
      break;
    }
  }

  return (uploadedCount: uploadedCount, stoppedBatch: stoppedBatch);
}

/// Uploads one queued [PendingPhotoUpload] row, updates Drift cache/retry backoff,
/// and cleans up the local persisted file on success.
Future<({PhotoUploadStepOutcome outcome, RoutePhoto? uploaded})>
uploadQueuedPhotoRow({
  required PendingPhotoUpload row,
  required String routeId,
  required PhotosDao photosDao,
  required RoutesDao routesDao,
  required PhotosApi photosApi,
  required PhotoPickerAdapter pickerAdapter,
  required void Function(double progress) onProgress,
  required void Function() onClearProgress,
}) async {
  await photosDao.updateUploadAttempt(
    id: row.id,
    status: 'uploading',
    attempts: row.attempts + 1,
  );
  onProgress(0.05);

  try {
    final uploaded = await photosApi.uploadRoutePhoto(
      routeId: routeId,
      filePath: row.localFilePath,
      filename: row.originalFilename,
      tzOffsetMinutes: row.tzOffsetMinutes,
      lon: row.lon,
      lat: row.lat,
      takenAt: row.takenAt,
      onSendProgress: (sent, total) {
        if (total > 0) onProgress((sent / total).clamp(0.0, 1.0));
      },
    );
    await photosDao.upsertCachedRoutePhoto(
      CachedRoutePhotosCompanion.insert(
        id: uploaded.id,
        routeId: uploaded.routeId,
        payloadJson: encodeRoutePhotoCache(uploaded),
      ),
    );
    await photosDao.deletePendingUpload(row.id);
    await pickerAdapter.deleteLocalFile(row.localFilePath);
    await routesDao.adjustPhotoCount(uploaded.routeId, 1).catchError((_) {});
    return (outcome: PhotoUploadStepOutcome.uploaded, uploaded: uploaded);
  } on ApiError catch (err) {
    final attempts = row.attempts + 1;
    final permanent = err is ClientApiError || err is ForbiddenApiError;
    await photosDao.updateUploadAttempt(
      id: row.id,
      status: permanent ? 'failed' : 'queued',
      attempts: attempts,
      nextRetryAt: permanent
          ? null
          : DateTime.now().toUtc().add(computePhotoRetryBackoff(attempts)),
      lastError: err.userMessage,
    );
    final stop = err is NetworkApiError || err is UnauthorizedApiError;
    return (
      outcome: stop
          ? PhotoUploadStepOutcome.stopBatch
          : PhotoUploadStepOutcome.skipped,
      uploaded: null,
    );
  } catch (_) {
    final attempts = row.attempts + 1;
    await photosDao.updateUploadAttempt(
      id: row.id,
      status: 'queued',
      attempts: attempts,
      nextRetryAt: DateTime.now().toUtc().add(
        computePhotoRetryBackoff(attempts),
      ),
      lastError: 'Błąd wysyłania zdjęcia.',
    );
    return (outcome: PhotoUploadStepOutcome.stopBatch, uploaded: null);
  } finally {
    onClearProgress();
  }
}
