import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tables.dart';

part 'app_database.g.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.defaults();
  ref.onDispose(db.close);
  return db;
});

/// Offline-first SQLite cache database (schema v2) for Ridge Mobile.
@DriftDatabase(
  tables: [CachedRoutes, RoutePlaces, OfflinePacks, CachedMapConfig],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase.defaults() : super(driftDatabase(name: 'ridge_mobile_cache'));

  /// Custom executor constructor for unit tests (e.g. `NativeDatabase.memory()`).
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(offlinePacks, offlinePacks.basemapName);
        await m.addColumn(offlinePacks, offlinePacks.tileCount);
        await m.addColumn(offlinePacks, offlinePacks.regionIdsJson);
        await m.addColumn(offlinePacks, offlinePacks.downloadedAt);
        await m.addColumn(offlinePacks, offlinePacks.errorMessage);
      }
    },
  );
}
