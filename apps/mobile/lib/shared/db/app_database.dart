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

/// Offline-first SQLite cache and GPS recording database (schema v3, WAL mode)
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
  int get schemaVersion => 3;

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
    },
  );
}
