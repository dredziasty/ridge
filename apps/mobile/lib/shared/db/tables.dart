import 'package:drift/drift.dart';

/// Cached saved & shared route summaries (plus optional Stage 3 geometry/elevation payloads).
class CachedRoutes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get distanceKm => real()();
  RealColumn get ascentM => real().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get tripDate => text().nullable()();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  BoolColumn get plannedForPrint =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get excludeFromStats =>
      boolean().withDefault(const Constant(false))();
  IntColumn get printCount => integer().withDefault(const Constant(0))();
  TextColumn get thumbnailPath => text().nullable()();
  TextColumn get accessRole => text().withDefault(const Constant('owner'))();
  TextColumn get ownerUsername => text().withDefault(const Constant(''))();
  TextColumn get ownerDisplayName => text().withDefault(const Constant(''))();
  IntColumn get sharedWithCount => integer().withDefault(const Constant(0))();
  IntColumn get photoCount => integer().withDefault(const Constant(0))();
  BoolColumn get isOfflineReady =>
      boolean().withDefault(const Constant(false))();
  TextColumn get geometryJson => text().nullable()();
  TextColumn get elevationProfileJson => text().nullable()();
  DateTimeColumn get syncedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Peaks, saddles, and huts cached along a route for offline elevation/detail sheets.
class RoutePlaces extends Table {
  TextColumn get routeId => text()();
  TextColumn get placeId => text()();
  TextColumn get name => text()();
  TextColumn get kind => text()();
  IntColumn get elevationM => integer().nullable()();
  RealColumn get lon => real()();
  RealColumn get lat => real()();
  RealColumn get routeDistanceM => real()();
  IntColumn get priorityRank => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {routeId, placeId};
}

/// Metadata tracking downloaded offline tile regions/packs.
class OfflinePacks extends Table {
  TextColumn get id => text()();
  TextColumn get routeId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get basemapId => text()();
  TextColumn get basemapName => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  IntColumn get minZoom => integer().withDefault(const Constant(10))();
  IntColumn get maxZoom => integer().withDefault(const Constant(15))();
  IntColumn get tileCount => integer().withDefault(const Constant(0))();
  TextColumn get regionIdsJson => text().withDefault(const Constant('[]'))();
  TextColumn get boundsJson => text()();
  DateTimeColumn get downloadedAt => dateTime().nullable()();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Singleton cache for `GET /tiles/providers` (`MapConfig`) so basemaps load offline.
class CachedMapConfig extends Table {
  IntColumn get id => integer()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
