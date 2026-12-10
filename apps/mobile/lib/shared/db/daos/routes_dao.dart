import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_database.dart';

final routesDaoProvider = Provider<RoutesDao>((ref) {
  return RoutesDao(ref.watch(appDatabaseProvider));
});

/// Filter scope matching the `"Trasy"` screen chips.
enum CachedRouteFilter { all, offline, mine, shared }

/// Data Access Object encapsulating SQLite queries on cached routes, places, and map config.
class RoutesDao {
  const RoutesDao(this._db);

  final AppDatabase _db;

  Future<List<CachedRoute>> listRoutes({
    CachedRouteFilter filter = CachedRouteFilter.all,
    String? searchQuery,
  }) async {
    final query = _db.select(_db.cachedRoutes);

    switch (filter) {
      case CachedRouteFilter.all:
        break;
      case CachedRouteFilter.offline:
        query.where((t) => t.isOfflineReady.equals(true));
      case CachedRouteFilter.mine:
        query.where((t) => t.accessRole.equals('owner'));
      case CachedRouteFilter.shared:
        query.where(
          (t) =>
              t.accessRole.equals('owner').not() |
              t.sharedWithCount.isBiggerThanValue(0),
        );
    }

    query.orderBy([
      (t) => OrderingTerm(
        expression: coalesce<String>([t.tripDate, t.createdAt]),
        mode: OrderingMode.desc,
      ),
      (t) => OrderingTerm.desc(t.createdAt),
    ]);

    final rows = await query.get();
    final trimmed = searchQuery?.trim().toLowerCase() ?? '';
    if (trimmed.isEmpty) {
      return rows;
    }

    return rows
        .where(
          (row) =>
              row.name.toLowerCase().contains(trimmed) ||
              row.tagsJson.toLowerCase().contains(trimmed) ||
              row.ownerDisplayName.toLowerCase().contains(trimmed),
        )
        .toList(growable: false);
  }

  Stream<List<CachedRoute>> watchAllRoutes() {
    final query = _db.select(_db.cachedRoutes)
      ..orderBy([
        (t) => OrderingTerm(
          expression: coalesce<String>([t.tripDate, t.createdAt]),
          mode: OrderingMode.desc,
        ),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    return query.watch();
  }

  /// Synchronizes route summaries returned by `GET /routes` into SQLite while
  /// preserving locally cached offline state, geometry payloads, and photo counts.
  Future<void> syncRouteSummaries(
    List<CachedRoutesCompanion> incoming, {
    Map<String, int>? photoCounts,
  }) async {
    await _db.transaction(() async {
      final existingRows = await _db.select(_db.cachedRoutes).get();
      final existingById = {for (final row in existingRows) row.id: row};
      final incomingIds = <String>{};

      await _db.batch((batch) {
        for (final entry in incoming) {
          final id = entry.id.value;
          incomingIds.add(id);
          final prev = existingById[id];
          final resolvedPhotoCount = photoCounts != null
              ? (photoCounts[id] ?? 0)
              : (prev?.photoCount ??
                    (entry.photoCount.present ? entry.photoCount.value : 0));

          final merged = entry.copyWith(
            photoCount: Value(resolvedPhotoCount),
            isOfflineReady: Value(prev?.isOfflineReady ?? false),
            geometryJson: Value(prev?.geometryJson),
            elevationProfileJson: Value(prev?.elevationProfileJson),
            syncedAt: Value(DateTime.now().toUtc()),
          );

          batch.insert(
            _db.cachedRoutes,
            merged,
            mode: InsertMode.insertOrReplace,
          );
        }
      });

      final staleIds = existingById.keys
          .where((id) => !incomingIds.contains(id))
          .toList(growable: false);
      if (staleIds.isNotEmpty) {
        await (_db.delete(
          _db.cachedRoutes,
        )..where((t) => t.id.isIn(staleIds))).go();
        await (_db.delete(
          _db.routePlaces,
        )..where((t) => t.routeId.isIn(staleIds))).go();
      }
    });
  }

  Future<void> updatePhotoCounts(Map<String, int> countsByRouteId) async {
    await _db.transaction(() async {
      final rows = await _db.select(_db.cachedRoutes).get();
      await _db.batch((batch) {
        for (final row in rows) {
          final nextCount = countsByRouteId[row.id] ?? 0;
          if (nextCount == row.photoCount) continue;
          batch.update(
            _db.cachedRoutes,
            CachedRoutesCompanion(photoCount: Value(nextCount)),
            where: (t) => t.id.equals(row.id),
          );
        }
      });
    });
  }

  Future<void> adjustPhotoCount(String routeId, int delta) async {
    final existing = await (_db.select(
      _db.cachedRoutes,
    )..where((t) => t.id.equals(routeId))).getSingleOrNull();
    if (existing == null) return;
    final nextCount = (existing.photoCount + delta).clamp(0, 1000000);
    await (_db.update(_db.cachedRoutes)..where((t) => t.id.equals(routeId)))
        .write(CachedRoutesCompanion(photoCount: Value(nextCount)));
  }

  Future<CachedRoute?> getRouteById(String routeId) {
    return (_db.select(
      _db.cachedRoutes,
    )..where((t) => t.id.equals(routeId))).getSingleOrNull();
  }

  /// Upserts a single route summary while preserving local offline state and geometry.
  Future<void> upsertRouteSummary(CachedRoutesCompanion entry) async {
    final id = entry.id.value;
    final prev = await getRouteById(id);
    final merged = entry.copyWith(
      photoCount: Value(
        prev?.photoCount ??
            (entry.photoCount.present ? entry.photoCount.value : 0),
      ),
      isOfflineReady: Value(prev?.isOfflineReady ?? false),
      geometryJson: Value(prev?.geometryJson),
      elevationProfileJson: Value(prev?.elevationProfileJson),
      syncedAt: Value(DateTime.now().toUtc()),
    );
    await _db
        .into(_db.cachedRoutes)
        .insert(merged, mode: InsertMode.insertOrReplace);
  }

  /// Upserts a full route detail including geometry and elevation profile while preserving local photoCount/offline state.
  Future<void> upsertRouteDetail(CachedRoutesCompanion entry) async {
    final id = entry.id.value;
    final prev = await getRouteById(id);
    final merged = entry.copyWith(
      photoCount: Value(
        prev?.photoCount ??
            (entry.photoCount.present ? entry.photoCount.value : 0),
      ),
      isOfflineReady: Value(prev?.isOfflineReady ?? false),
      syncedAt: Value(DateTime.now().toUtc()),
    );
    await _db
        .into(_db.cachedRoutes)
        .insert(merged, mode: InsertMode.insertOrReplace);
  }

  Future<void> replaceRoutePlaces(
    String routeId,
    List<RoutePlacesCompanion> places,
  ) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.routePlaces,
      )..where((t) => t.routeId.equals(routeId))).go();
      if (places.isEmpty) return;
      await _db.batch((batch) {
        batch.insertAll(
          _db.routePlaces,
          places,
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

  Future<List<RoutePlace>> listRoutePlaces(String routeId) {
    final query = _db.select(_db.routePlaces)
      ..where((t) => t.routeId.equals(routeId))
      ..orderBy([(t) => OrderingTerm.asc(t.routeDistanceM)]);
    return query.get();
  }

  Future<void> setOfflineReady(String routeId, {required bool ready}) async {
    await (_db.update(_db.cachedRoutes)..where((t) => t.id.equals(routeId)))
        .write(CachedRoutesCompanion(isOfflineReady: Value(ready)));
  }

  Future<void> deleteRouteById(String routeId) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.cachedRoutes,
      )..where((t) => t.id.equals(routeId))).go();
      await (_db.delete(
        _db.routePlaces,
      )..where((t) => t.routeId.equals(routeId))).go();
    });
  }

  Future<void> saveMapConfigJson(String payloadJson) async {
    await _db
        .into(_db.cachedMapConfig)
        .insertOnConflictUpdate(
          CachedMapConfigCompanion.insert(
            id: const Value(1),
            payloadJson: payloadJson,
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<String?> loadMapConfigJson() async {
    final row = await (_db.select(
      _db.cachedMapConfig,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    return row?.payloadJson;
  }

  Future<void> clearAllUserData() async {
    await _db.transaction(() async {
      await _db.delete(_db.cachedRoutes).go();
      await _db.delete(_db.routePlaces).go();
      await _db.delete(_db.offlinePacks).go();
      await _db.delete(_db.cachedMapConfig).go();
      await _db.delete(_db.pendingRouteUploads).go();
    });
  }
}
