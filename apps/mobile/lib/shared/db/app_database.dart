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

/// Offline-first SQLite cache, GPS recording, photo queue, and stats database (schema v4, WAL mode)
/// for safe cross-isolate persistence across the UI and Android foreground service.
@DriftDatabase(
  tables: [
    CachedRoutes,
    RoutePlaces,
    OfflinePacks,
    CachedMapConfig,
    RecordedSessions,
    RecordedPoints,
    PendingRouteUploads,
    PendingPhotoUploads,
    CachedRoutePhotos,
    CachedStatsSnapshots,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase.defaults()
    : super(
        driftDatabase(
          name: 'ridge_mobile_cache',
          native: DriftNativeOptions(
            shareAcrossIsolates: true,
            setup: (db) {
              db.execute('PRAGMA journal_mode = WAL;');
              db.execute('PRAGMA busy_timeout = 5000;');
            },
          ),
        ),
      );

  /// Custom executor constructor for unit tests (e.g. `NativeDatabase.memory()`).
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 4;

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
      if (from < 3) {
        await m.createTable(recordedSessions);
        await m.createTable(recordedPoints);
        await m.createTable(pendingRouteUploads);
      }
      if (from < 4) {
        await m.createTable(pendingPhotoUploads);
        await m.createTable(cachedRoutePhotos);
        await m.createTable(cachedStatsSnapshots);
      }
    },
  );
}
