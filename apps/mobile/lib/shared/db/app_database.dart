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

/// Offline-first SQLite cache database (schema v1) for Ridge Mobile.
@DriftDatabase(
  tables: [CachedRoutes, RoutePlaces, OfflinePacks, CachedMapConfig],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase.defaults() : super(driftDatabase(name: 'ridge_mobile_cache'));

  /// Custom executor constructor for unit tests (e.g. `NativeDatabase.memory()`).
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;
}
