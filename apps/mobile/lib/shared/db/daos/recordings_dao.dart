import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_database.dart';

final recordingsDaoProvider = Provider<RecordingsDao>((ref) {
  return RecordingsDao(ref.watch(appDatabaseProvider));
});

/// Data Access Object for crash-safe GPS recording sessions, track points, and
/// offline `POST /routes` upload queue entries.
class RecordingsDao {
  const RecordingsDao(this._db);

  final AppDatabase _db;

  Future<void> createSession({
    required String id,
    required String preset,
    required DateTime startedAt,
  }) async {
    await _db
        .into(_db.recordedSessions)
        .insert(
          RecordedSessionsCompanion.insert(
            id: id,
            status: const Value('recording'),
            preset: Value(preset),
            startedAt: startedAt.toUtc(),
            updatedAt: Value(startedAt.toUtc()),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> appendPoint({
    required String sessionId,
    required int seq,
    required double lat,
    required double lon,
    required double? ele,
    required double? accuracyM,
    required int timestampSec,
    required int elapsedSec,
    required double distanceM,
    required double ascentM,
  }) async {
    await _db.transaction(() async {
      await _db
          .into(_db.recordedPoints)
          .insert(
            RecordedPointsCompanion.insert(
              sessionId: sessionId,
              seq: seq,
              lat: lat,
              lon: lon,
              ele: Value(ele),
              accuracyM: Value(accuracyM),
              timestampSec: timestampSec,
            ),
            mode: InsertMode.insertOrReplace,
          );
      await (_db.update(
        _db.recordedSessions,
      )..where((t) => t.id.equals(sessionId))).write(
        RecordedSessionsCompanion(
          elapsedSec: Value(elapsedSec),
          distanceM: Value(distanceM),
          ascentM: Value(ascentM),
          pointCount: Value(seq + 1),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
    });
  }

  Future<void> updateSessionProgress({
    required String sessionId,
    String? status,
    int? elapsedSec,
    double? distanceM,
    double? ascentM,
    int? pointCount,
  }) async {
    await (_db.update(
      _db.recordedSessions,
    )..where((t) => t.id.equals(sessionId))).write(
      RecordedSessionsCompanion(
        status: status != null ? Value(status) : const Value.absent(),
        elapsedSec: elapsedSec != null
            ? Value(elapsedSec)
            : const Value.absent(),
        distanceM: distanceM != null ? Value(distanceM) : const Value.absent(),
        ascentM: ascentM != null ? Value(ascentM) : const Value.absent(),
        pointCount: pointCount != null
            ? Value(pointCount)
            : const Value.absent(),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<RecordedSession?> getSessionById(String sessionId) {
    return (_db.select(
      _db.recordedSessions,
    )..where((t) => t.id.equals(sessionId))).getSingleOrNull();
  }

  /// Returns the most recent unfinished recording session (`recording` or `paused`).
  Future<RecordedSession?> findUnfinishedSession() {
    final query = _db.select(_db.recordedSessions)
      ..where((t) => t.status.isIn(const ['recording', 'paused']))
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
      ..limit(1);
    return query.getSingleOrNull();
  }

  Future<List<RecordedPoint>> listPoints(String sessionId) {
    final query = _db.select(_db.recordedPoints)
      ..where((t) => t.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm.asc(t.seq)]);
    return query.get();
  }

  Future<void> deleteSession(String sessionId) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.recordedPoints,
      )..where((t) => t.sessionId.equals(sessionId))).go();
      await (_db.delete(
        _db.recordedSessions,
      )..where((t) => t.id.equals(sessionId))).go();
    });
  }

  Future<void> enqueueUpload({
    required String id,
    String? sessionId,
    required String name,
    required double distanceKm,
    required String payloadJson,
    required bool excludeFromStats,
  }) async {
    await _db
        .into(_db.pendingRouteUploads)
        .insert(
          PendingRouteUploadsCompanion.insert(
            id: id,
            sessionId: Value(sessionId),
            name: name,
            distanceKm: distanceKm,
            payloadJson: payloadJson,
            excludeFromStats: Value(excludeFromStats),
            status: const Value('pending'),
            createdAt: Value(DateTime.now().toUtc()),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<List<PendingRouteUpload>> listPendingUploads() {
    final query = _db.select(_db.pendingRouteUploads)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.get();
  }

  Stream<List<PendingRouteUpload>> watchPendingUploads() {
    final query = _db.select(_db.pendingRouteUploads)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch();
  }

  Future<void> markUploadAttempt({
    required String id,
    required String status,
    required int attempts,
    String? lastError,
  }) async {
    await (_db.update(
      _db.pendingRouteUploads,
    )..where((t) => t.id.equals(id))).write(
      PendingRouteUploadsCompanion(
        status: Value(status),
        attempts: Value(attempts),
        lastError: Value(lastError),
      ),
    );
  }

  Future<void> deleteUpload(String id) async {
    await (_db.delete(
      _db.pendingRouteUploads,
    )..where((t) => t.id.equals(id))).go();
  }

  Future<void> clearPendingUploads() async {
    await _db.delete(_db.pendingRouteUploads).go();
  }
}
