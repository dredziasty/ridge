import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_database.dart';

final statsDaoProvider = Provider<StatsDao>((ref) {
  return StatsDao(ref.watch(appDatabaseProvider));
});

/// Data Access Object caching `GET /routes/stats` snapshots per `(scope, year)`.
class StatsDao {
  const StatsDao(this._db);

  final AppDatabase _db;

  static String buildCacheKey({required String scope, int? year}) =>
      '$scope:${year?.toString() ?? 'all'}';

  Future<CachedStatsSnapshot?> getSnapshot({required String scope, int? year}) {
    final key = buildCacheKey(scope: scope, year: year);
    return (_db.select(
      _db.cachedStatsSnapshots,
    )..where((t) => t.cacheKey.equals(key))).getSingleOrNull();
  }

  Future<void> saveSnapshot({
    required String scope,
    int? year,
    required String payloadJson,
  }) async {
    final key = buildCacheKey(scope: scope, year: year);
    await _db
        .into(_db.cachedStatsSnapshots)
        .insert(
          CachedStatsSnapshotsCompanion.insert(
            cacheKey: key,
            scope: scope,
            year: Value(year),
            payloadJson: payloadJson,
            updatedAt: Value(DateTime.now().toUtc()),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> clearAll() async {
    await _db.delete(_db.cachedStatsSnapshots).go();
  }
}
