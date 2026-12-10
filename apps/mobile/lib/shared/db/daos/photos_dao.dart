import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_database.dart';

final photosDaoProvider = Provider<PhotosDao>((ref) {
  return PhotosDao(ref.watch(appDatabaseProvider));
});

/// Data Access Object for offline pending photo uploads and cached route photo metadata.
class PhotosDao {
  const PhotosDao(this._db);

  final AppDatabase _db;

  Future<void> enqueuePhoto({
    required String id,
    required String localFilePath,
    required String originalFilename,
    String? routeId,
    String? localRecordingId,
    double? lon,
    double? lat,
    required int tzOffsetMinutes,
    String? takenAt,
  }) async {
    await _db
        .into(_db.pendingPhotoUploads)
        .insert(
          PendingPhotoUploadsCompanion.insert(
            id: id,
            localFilePath: localFilePath,
            originalFilename: originalFilename,
            routeId: Value(routeId),
            localRecordingId: Value(localRecordingId),
            lon: Value(lon),
            lat: Value(lat),
            tzOffsetMinutes: Value(tzOffsetMinutes),
            takenAt: Value(takenAt),
            status: const Value('queued'),
            createdAt: Value(DateTime.now().toUtc()),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<List<PendingPhotoUpload>> listPendingUploads() {
    final query = _db.select(_db.pendingPhotoUploads)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.get();
  }

  Stream<List<PendingPhotoUpload>> watchPendingUploads() {
    final query = _db.select(_db.pendingPhotoUploads)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch();
  }

  Future<List<PendingPhotoUpload>> listPendingForRecording(
    String localRecordingId,
  ) {
    final query = _db.select(_db.pendingPhotoUploads)
      ..where((t) => t.localRecordingId.equals(localRecordingId))
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.get();
  }

  /// Binds all offline field photos captured during a local recording to its created server route.
  Future<int> bindRecordingPhotosToRoute({
    required String localRecordingId,
    required String routeId,
  }) async {
    return (_db.update(
      _db.pendingPhotoUploads,
    )..where((t) => t.localRecordingId.equals(localRecordingId))).write(
      PendingPhotoUploadsCompanion(
        routeId: Value(routeId),
        localRecordingId: const Value(null),
        status: const Value('queued'),
        nextRetryAt: const Value(null),
      ),
    );
  }

  Future<void> updateUploadAttempt({
    required String id,
    required String status,
    required int attempts,
    DateTime? nextRetryAt,
    String? lastError,
  }) async {
    await (_db.update(
      _db.pendingPhotoUploads,
    )..where((t) => t.id.equals(id))).write(
      PendingPhotoUploadsCompanion(
        status: Value(status),
        attempts: Value(attempts),
        nextRetryAt: Value(nextRetryAt),
        lastError: Value(lastError),
      ),
    );
  }

  Future<void> resetForImmediateRetry(String id) async {
    await (_db.update(
      _db.pendingPhotoUploads,
    )..where((t) => t.id.equals(id))).write(
      const PendingPhotoUploadsCompanion(
        status: Value('queued'),
        nextRetryAt: Value(null),
        lastError: Value(null),
      ),
    );
  }

  Future<PendingPhotoUpload?> getPendingById(String id) {
    return (_db.select(
      _db.pendingPhotoUploads,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> deletePendingUpload(String id) async {
    await (_db.delete(
      _db.pendingPhotoUploads,
    )..where((t) => t.id.equals(id))).go();
  }

  Future<List<PendingPhotoUpload>> deletePendingForRecording(
    String localRecordingId,
  ) async {
    final rows = await listPendingForRecording(localRecordingId);
    if (rows.isNotEmpty) {
      await (_db.delete(
        _db.pendingPhotoUploads,
      )..where((t) => t.localRecordingId.equals(localRecordingId))).go();
    }
    return rows;
  }

  Future<List<CachedRoutePhoto>> listCachedRoutePhotos(String routeId) {
    final query = _db.select(_db.cachedRoutePhotos)
      ..where((t) => t.routeId.equals(routeId))
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return query.get();
  }

  Future<void> replaceCachedRoutePhotos(
    String routeId,
    List<CachedRoutePhotosCompanion> entries,
  ) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.cachedRoutePhotos,
      )..where((t) => t.routeId.equals(routeId))).go();
      if (entries.isNotEmpty) {
        await _db.batch((b) => b.insertAll(_db.cachedRoutePhotos, entries));
      }
    });
  }

  Future<void> upsertCachedRoutePhoto(CachedRoutePhotosCompanion entry) async {
    await _db
        .into(_db.cachedRoutePhotos)
        .insert(entry, mode: InsertMode.insertOrReplace);
  }

  Future<void> deleteCachedRoutePhoto(String photoId) async {
    await (_db.delete(
      _db.cachedRoutePhotos,
    )..where((t) => t.id.equals(photoId))).go();
  }
}
