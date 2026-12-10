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

/// Active or crashed GPS recording sessions persisted for cross-isolate crash recovery.
class RecordedSessions extends Table {
  TextColumn get id => text()();
  TextColumn get status => text().withDefault(const Constant('recording'))();
  TextColumn get preset => text().withDefault(const Constant('balanced'))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get elapsedSec => integer().withDefault(const Constant(0))();
  RealColumn get distanceM => real().withDefault(const Constant(0.0))();
  RealColumn get ascentM => real().withDefault(const Constant(0.0))();
  IntColumn get pointCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Individual filtered GPS track points written sequentially during background recording.
class RecordedPoints extends Table {
  TextColumn get sessionId => text()();
  IntColumn get seq => integer()();
  RealColumn get lat => real()();
  RealColumn get lon => real()();
  RealColumn get ele => real().nullable()();
  RealColumn get accuracyM => real().nullable()();
  IntColumn get timestampSec => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId, seq};
}

/// Offline upload queue for recorded hikes and imported GPX tracks awaiting `POST /routes`.
class PendingRouteUploads extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text().nullable()();
  TextColumn get name => text()();
  RealColumn get distanceKm => real()();
  TextColumn get payloadJson => text()();
  BoolColumn get excludeFromStats =>
      boolean().withDefault(const Constant(false))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Persistent offline queue for field camera & gallery photos awaiting `POST /routes/{id}/photos`.
class PendingPhotoUploads extends Table {
  TextColumn get id => text()();
  TextColumn get localFilePath => text()();
  TextColumn get originalFilename => text()();
  TextColumn get routeId => text().nullable()();
  TextColumn get localRecordingId => text().nullable()();
  RealColumn get lon => real().nullable()();
  RealColumn get lat => real().nullable()();
  IntColumn get tzOffsetMinutes => integer().withDefault(const Constant(0))();
  TextColumn get takenAt => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('queued'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Offline-cached server photo metadata per route so galleries and map pins work offline.
class CachedRoutePhotos extends Table {
  TextColumn get id => text()();
  TextColumn get routeId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Offline-cached `GET /routes/stats` JSON snapshots keyed by `(scope, year)`.
class CachedStatsSnapshots extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get scope => text()();
  IntColumn get year => integer().nullable()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {cacheKey};
}
