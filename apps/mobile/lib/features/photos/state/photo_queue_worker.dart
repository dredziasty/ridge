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
