import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_database.dart';

final offlinePacksDaoProvider = Provider<OfflinePacksDao>((ref) {
  return OfflinePacksDao(ref.watch(appDatabaseProvider));
});

/// Data Access Object encapsulating SQLite queries for per-route offline corridor packs.
class OfflinePacksDao {
  const OfflinePacksDao(this._db);

  final AppDatabase _db;

  Future<List<OfflinePack>> listPacks() {
    final query = _db.select(_db.offlinePacks)
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    return query.get();
  }

  Stream<List<OfflinePack>> watchPacks() {
    final query = _db.select(_db.offlinePacks)
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    return query.watch();
  }

  Future<OfflinePack?> getPackById(String packId) {
    return (_db.select(
      _db.offlinePacks,
    )..where((t) => t.id.equals(packId))).getSingleOrNull();
  }

  Future<OfflinePack?> getPackByRouteId(String routeId) {
    return (_db.select(
      _db.offlinePacks,
    )..where((t) => t.routeId.equals(routeId))).getSingleOrNull();
  }

  Future<void> upsertPack(OfflinePacksCompanion entry) {
    return _db
        .into(_db.offlinePacks)
        .insert(entry, mode: InsertMode.insertOrReplace);
  }

  Future<void> deletePackById(String packId) async {
    await (_db.delete(
      _db.offlinePacks,
    )..where((t) => t.id.equals(packId))).go();
  }

  /// Returns a map of `routeId -> sizeBytes` for every pack in `ready` status.
  Future<Map<String, int>> listReadySizeBytesByRouteId() async {
    final rows = await (_db.select(
      _db.offlinePacks,
    )..where((t) => t.status.equals('ready'))).get();
    final out = <String, int>{};
    for (final row in rows) {
      final rid = row.routeId;
      if (rid != null && rid.isNotEmpty) {
        out[rid] = row.sizeBytes;
      }
    }
    return out;
  }

  /// Reactive map of `routeId -> sizeBytes` for all `ready` offline packs.
  Stream<Map<String, int>> watchReadySizeBytesByRouteId() {
    final query = _db.select(_db.offlinePacks)
      ..where((t) => t.status.equals('ready'));
    return query.watch().map((rows) {
      final out = <String, int>{};
      for (final row in rows) {
        final rid = row.routeId;
        if (rid != null && rid.isNotEmpty) {
          out[rid] = row.sizeBytes;
        }
      }
      return out;
    });
  }
}
