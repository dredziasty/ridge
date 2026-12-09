import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/db/daos/routes_dao.dart';

CachedRoutesCompanion _routeRow({
  required String id,
  required String name,
  double distanceKm = 12.5,
  double? ascentM = 650,
  String createdAt = '2026-08-01T10:00:00Z',
  String? tripDate,
  String tagsJson = '["Tatry"]',
  String accessRole = 'owner',
  String ownerDisplayName = 'Jan Góral',
  int sharedWithCount = 0,
  int photoCount = 0,
}) {
  return CachedRoutesCompanion.insert(
    id: id,
    name: name,
    distanceKm: distanceKm,
    ascentM: Value(ascentM),
    createdAt: createdAt,
    tripDate: Value(tripDate),
    tagsJson: Value(tagsJson),
    accessRole: Value(accessRole),
    ownerDisplayName: Value(ownerDisplayName),
    sharedWithCount: Value(sharedWithCount),
    photoCount: Value(photoCount),
  );
}

void main() {
  late AppDatabase db;
  late RoutesDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RoutesDao(db);
  });

  tearDown(() => db.close());

  test(
    'syncRouteSummaries upserts, filters by scope/query, preserves offline flag, and prunes stale routes',
    () async {
      await dao.syncRouteSummaries(
        [
          _routeRow(
            id: 'r-1',
            name: 'Rysy z Morskiego Oka',
            tripDate: '2026-08-14',
            tagsJson: '["Tatry","Wysokie"]',
          ),
          _routeRow(
            id: 'r-2',
            name: 'Babia Góra Perć Akademików',
            tripDate: '2026-07-10',
            accessRole: 'editor',
            ownerDisplayName: 'Anna Nowak',
            tagsJson: '["Beskidy"]',
          ),
          _routeRow(
            id: 'r-3',
            name: 'Giewont przez Kondratową',
            tripDate: '2026-09-01',
            sharedWithCount: 2,
            tagsJson: '["Tatry"]',
          ),
        ],
        photoCounts: const {'r-1': 5, 'r-2': 2},
      );

      await dao.setOfflineReady('r-1', ready: true);

      // Default ordering puts latest trip_date first
      final all = await dao.listRoutes();
      expect(all.map((r) => r.id).toList(), ['r-3', 'r-1', 'r-2']);
      expect(all.firstWhere((r) => r.id == 'r-1').photoCount, 5);

      // Scope filters
      final offline = await dao.listRoutes(filter: CachedRouteFilter.offline);
      expect(offline.map((r) => r.id).toList(), ['r-1']);

      final mine = await dao.listRoutes(filter: CachedRouteFilter.mine);
      expect(mine.map((r) => r.id).toList(), ['r-3', 'r-1']);

      final shared = await dao.listRoutes(filter: CachedRouteFilter.shared);
      expect(shared.map((r) => r.id).toList(), ['r-3', 'r-2']);

      // Search substring matches name, tag, and owner
      final byTag = await dao.listRoutes(searchQuery: 'beskidy');
      expect(byTag.map((r) => r.id).toList(), ['r-2']);

      // Re-sync updates name, preserves offline flag on r-1, and prunes deleted r-3
      await dao.syncRouteSummaries(
        [
          _routeRow(
            id: 'r-1',
            name: 'Rysy — zaktualizowana',
            tripDate: '2026-08-14',
          ),
          _routeRow(
            id: 'r-2',
            name: 'Babia Góra Perć Akademików',
            tripDate: '2026-07-10',
            accessRole: 'editor',
          ),
        ],
        photoCounts: const {'r-1': 7},
      );

      final afterSync = await dao.listRoutes();
      expect(afterSync.map((r) => r.id).toList(), ['r-1', 'r-2']);
      expect(afterSync.first.name, 'Rysy — zaktualizowana');
      expect(afterSync.first.isOfflineReady, isTrue);
      expect(afterSync.first.photoCount, 7);
    },
  );

  test(
    'adjustPhotoCount, deleteRouteById, mapConfig cache, and clearAllUserData',
    () async {
      await dao.syncRouteSummaries([_routeRow(id: 'r-1', name: 'Test')]);
      await dao.adjustPhotoCount('r-1', 3);
      expect((await dao.listRoutes()).single.photoCount, 3);

      await dao.adjustPhotoCount('r-1', -10);
      expect((await dao.listRoutes()).single.photoCount, 0);

      await dao.saveMapConfigJson('{"basemaps":[]}');
      expect(await dao.loadMapConfigJson(), '{"basemaps":[]}');

      await dao.deleteRouteById('r-1');
      expect(await dao.listRoutes(), isEmpty);

      await dao.clearAllUserData();
      expect(await dao.loadMapConfigJson(), isNull);
    },
  );
}
