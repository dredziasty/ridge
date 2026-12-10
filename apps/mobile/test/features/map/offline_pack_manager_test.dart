import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart'
    show OfflineResourceErrorReason, OfflineResourceException;
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/api/places_api.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/map/state/map_controller.dart';
import 'package:ridge_mobile/features/map/state/offline_pack_manager.dart';
import 'package:ridge_mobile/features/routes/api/routes_api.dart';
import 'package:ridge_mobile/features/routes/model/route_detail_models.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/db/daos/offline_packs_dao.dart';
import 'package:ridge_mobile/shared/db/daos/routes_dao.dart';
import 'package:ridge_mobile/shared/geo/corridor_builder.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/platform/offline_map_adapter.dart';

class _TestAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    serverConfig: ServerConfig(
      displayUrl: 'https://ridge.example.com',
      apiBaseUrl: 'https://ridge.example.com/api',
    ),
  );
}

class _TestMapController extends MapViewController {
  @override
  MapViewState build() => const MapViewState(
    mapConfig: MapConfig(
      basemaps: [_testBasemap],
      demUrl: '',
      hikingOverlayUrl: '',
      mtbOverlayUrl: '',
      trailsTilesUrl: '/tiles/trails/{z}/{x}/{y}.pbf',
    ),
    selectedBasemapId: 'freemap',
    showVectorTrails: true,
  );
}

const _testBasemap = BasemapProvider(
  id: 'freemap',
  name: 'Freemap Outdoor',
  group: 'topo',
  kind: BasemapKind.raster,
  url: 'https://tiles.example.com/{z}/{x}/{y}.png',
  tileSize: 256,
  maxZoom: 16,
  attribution: 'Freemap',
  enabled: true,
);

class _FakePlacesApi implements PlacesApi {
  @override
  Future<List<RouteProfilePlace>> fetchPlacesAlongRoute(
    List<GeoCoord> coords, {
    double radiusM = 100.0,
    int limit = 16,
  }) async => const [
    RouteProfilePlace(
      id: 'p-1',
      name: 'Rysy',
      kind: 'peak',
      elevationM: 2499,
      lon: 20.088,
      lat: 49.179,
      routeDistanceM: 3500,
    ),
  ];

  @override
  Future<PlaceSearchResult> searchPlaces(String query, {int limit = 10}) async {
    return const PlaceSearchResult(items: [], indexed: true);
  }

  @override
  Future<List<PlaceResult>> listRecentPlaces() async => const [];

  @override
  Future<void> recordRecentPlace(PlaceResult place) async {}

  @override
  Future<void> deleteRecentPlace(String placeId) async {}

  @override
  Future<void> clearRecentPlaces() async {}
}

class _FakeRoutesApi implements RoutesApi {
  _FakeRoutesApi(this.route);

  final SavedRoute route;

  @override
  Future<SavedRoute> fetchRouteDetail(String routeId) async => route;

  @override
  Future<RouteSummary> createRoute(CreateRouteRequestDto request) async =>
      route.summary;

  @override
  Future<RouteSummary> createRouteFromRawPayload(
    Map<String, dynamic> payload,
  ) async => route.summary;

  @override
  Future<List<RouteSummary>> fetchRoutes() async => [route.summary];

  @override
  Future<Map<String, int>> fetchPhotoCounts() async => const {};

  @override
  Future<RouteSummary> updateRouteMeta(
    String routeId,
    UpdateRouteMetaPatch patch,
  ) async => route.summary;

  @override
  Future<RouteSummary> setRouteStatsExclusion(
    String routeId, {
    required bool excludeFromStats,
  }) async => route.summary;

  @override
  Future<RouteSummary> copyRoute(String routeId, {String? name}) async =>
      route.summary;

  @override
  Future<void> deleteRoute(String routeId) async {}

  @override
  Future<List<RouteShare>> listRouteShares(String routeId) async => const [];

  @override
  Future<RouteShare> upsertRouteShare(
    String routeId, {
    required String userId,
    required RouteSharePermission permission,
  }) async => throw UnimplementedError();

  @override
  Future<void> deleteRouteShare(String routeId, String targetUserId) async {}

  @override
  Future<void> leaveSharedRoute(String routeId) async {}

  @override
  Future<List<PeerUser>> listPeerUsers() async => const [];
}

class _FakeOfflineMapAdapter implements OfflineMapAdapter {
  int _nextRegionId = 100;
  final List<int> deletedRegions = [];
  final List<String> writtenStyles = [];
  final List<String> deletedStyles = [];
  bool packedDb = false;

  /// Optional custom handler per box call index (0-based).
  Stream<OfflineBoxProgress> Function(int callIdx, int regionId)? onDownloadBox;
  int _callCount = 0;

  @override
  bool get isSupported => true;

  @override
  Future<String> writeStyleFile({
    required String packId,
    required String styleJson,
  }) async {
    writtenStyles.add(packId);
    return 'file:///offline_styles/$packId.json';
  }

  @override
  Future<void> deleteStyleFile(String packId) async {
    deletedStyles.add(packId);
  }

  @override
  Stream<OfflineBoxProgress> downloadBoxRegion({
    required String styleUrl,
    required CorridorBox box,
    required double minZoom,
    required double maxZoom,
    Map<String, Object?> metadata = const {},
  }) {
    final callIdx = _callCount++;
    final regionId = _nextRegionId++;
    if (onDownloadBox != null) {
      return onDownloadBox!(callIdx, regionId);
    }
    return Stream<OfflineBoxProgress>.fromIterable([
      OfflineBoxProgress(
        regionId: regionId,
        completedTiles: 10,
        requiredTiles: 20,
        completedBytes: 250 * 1024,
        complete: false,
        progress: 0.5,
      ),
      OfflineBoxProgress(
        regionId: regionId,
        completedTiles: 20,
        requiredTiles: 20,
        completedBytes: 512 * 1024,
        complete: true,
        progress: 1.0,
      ),
    ]);
  }

  @override
  Future<void> deleteRegion(int regionId) async {
    deletedRegions.add(regionId);
  }

  @override
  Future<List<int>> listRegionIds() async => const [];

  @override
  Future<void> clearAmbientCache() async {}

  @override
  Future<void> packDatabase() async {
    packedDb = true;
  }

  @override
  void dispose() {}
}

SavedRoute _diagonalRoute() {
  // ~8 km diagonal mountain track producing multiple corridor boxes.
  final coords = List<GeoCoord>.generate(
    12,
    (i) => GeoCoord(lon: 20.00 + i * 0.008, lat: 49.18 + i * 0.005),
  );
  return SavedRoute(
    summary: const RouteSummary(
      id: 'r-diag',
      name: 'Grań Tatr',
      distanceKm: 8.4,
      ascentM: 920,
      createdAt: '2026-08-14T10:00:00Z',
    ),
    routeCoords: coords,
    elevationProfile: const [
      ElevationSample(distanceM: 0, elevationM: 1200),
      ElevationSample(distanceM: 8400, elevationM: 2120),
    ],
  );
}

void main() {
  late AppDatabase db;
  late RoutesDao routesDao;
  late OfflinePacksDao packsDao;
  late _FakeOfflineMapAdapter adapter;
  late SavedRoute route;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    routesDao = RoutesDao(db);
    packsDao = OfflinePacksDao(db);
    adapter = _FakeOfflineMapAdapter();
    route = _diagonalRoute();
  });

  tearDown(() => db.close());

  ProviderContainer makeContainer() {
    return ProviderContainer(
      overrides: [
        routesDaoProvider.overrideWithValue(routesDao),
        offlinePacksDaoProvider.overrideWithValue(packsDao),
        offlineMapAdapterProvider.overrideWithValue(adapter),
        placesApiProvider.overrideWithValue(_FakePlacesApi()),
        routesApiProvider.overrideWithValue(_FakeRoutesApi(route)),
        authControllerProvider.overrideWith(_TestAuthController.new),
        mapControllerProvider.overrideWith(_TestMapController.new),
      ],
    );
  }

  test(
    'downloads corridor boxes, caches route & POIs, marks ready, and deletes cleanly',
    () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final sub = container.listen(offlinePackManagerProvider, (_, _) {});
      addTearDown(sub.close);

      final progressSnapshots = <double>[];
      container.listen<OfflinePacksState>(offlinePackManagerProvider, (
        _,
        next,
      ) {
        final active = next.activeDownloadForRoute(route.id);
        if (active != null) progressSnapshots.add(active.progress);
      });

      final manager = container.read(offlinePackManagerProvider.notifier);
      await manager.downloadRoutePack(
        route: route,
        basemap: _testBasemap,
        maxZoom: 15,
        includeVectorTrails: true,
      );

      // Wait one event loop turn for Drift stream update
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final pack = container
          .read(offlinePackManagerProvider)
          .packForRoute(route.id);
      expect(pack, isNotNull);
      expect(pack!.status, OfflinePackStatus.ready);
      expect(pack.regionIds.length, greaterThanOrEqualTo(2));
      expect(pack.sizeBytes, greaterThan(0));
      expect(pack.downloadedAt, isNotNull);
      expect(progressSnapshots, isNotEmpty);

      // Verify offline route & POIs persisted in Drift
      final cachedRoute = await routesDao.getRouteById(route.id);
      expect(cachedRoute?.isOfflineReady, isTrue);
      expect(cachedRoute?.geometryJson, isNotNull);
      final cachedPlaces = await routesDao.listRoutePlaces(route.id);
      expect(cachedPlaces.single.name, 'Rysy');

      // Delete pack cleanly removes every MapLibre region + style file + DB row
      final expectedRegionIds = List<int>.of(pack.regionIds);
      await manager.deletePack(pack);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(adapter.deletedRegions, containsAll(expectedRegionIds));
      expect(adapter.deletedStyles, contains(pack.id));
      expect(adapter.packedDb, isTrue);
      expect(await packsDao.getPackByRouteId(route.id), isNull);
      expect((await routesDao.getRouteById(route.id))?.isOfflineReady, isFalse);
    },
  );

  test(
    'cancelDownload stops stream, deletes partial regions & style, and clears DB row',
    () async {
      final boxController = StreamController<OfflineBoxProgress>();
      adapter.onDownloadBox = (callIdx, regionId) {
        if (callIdx == 0) {
          return Stream<OfflineBoxProgress>.value(
            OfflineBoxProgress(
              regionId: regionId,
              completedTiles: 10,
              requiredTiles: 10,
              completedBytes: 128 * 1024,
              complete: true,
              progress: 1.0,
            ),
          );
        }
        return boxController.stream;
      };

      final container = makeContainer();
      addTearDown(container.dispose);
      addTearDown(boxController.close);

      final sub = container.listen(offlinePackManagerProvider, (_, _) {});
      addTearDown(sub.close);
      final manager = container.read(offlinePackManagerProvider.notifier);

      final downloadFuture = manager.downloadRoutePack(
        route: route,
        basemap: _testBasemap,
        maxZoom: 15,
        includeVectorTrails: true,
      );

      // Emit one event on box 1, then cancel
      await Future<void>.delayed(const Duration(milliseconds: 20));
      boxController.add(
        const OfflineBoxProgress(
          regionId: 101,
          completedTiles: 4,
          requiredTiles: 20,
          completedBytes: 64 * 1024,
          complete: false,
          progress: 0.2,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await manager.cancelDownload(route.id);
      await boxController.close();
      await downloadFuture;

      expect(adapter.deletedRegions, containsAll([100, 101]));
      expect(adapter.deletedStyles, contains('route_${route.id}'));
      expect(await packsDao.getPackByRouteId(route.id), isNull);
    },
  );

  test(
    'partial failure marks status partial and retryOrRefreshPack recovers to ready',
    () async {
      var shouldFailSecondBox = true;
      adapter.onDownloadBox = (callIdx, regionId) async* {
        if (shouldFailSecondBox && callIdx == 1) {
          for (var e = 0; e < 5; e++) {
            yield* Stream<OfflineBoxProgress>.error(
              OfflineResourceException(
                regionId: regionId,
                reason: OfflineResourceErrorReason.connection,
                details: 'Network lost',
              ),
            );
          }
          return;
        }
        yield OfflineBoxProgress(
          regionId: regionId,
          completedTiles: 15,
          requiredTiles: 15,
          completedBytes: 300 * 1024,
          complete: true,
          progress: 1.0,
        );
      };

      final container = makeContainer();
      addTearDown(container.dispose);
      final sub = container.listen(offlinePackManagerProvider, (_, _) {});
      addTearDown(sub.close);
      final manager = container.read(offlinePackManagerProvider.notifier);

      await manager.downloadRoutePack(
        route: route,
        basemap: _testBasemap,
        maxZoom: 15,
        includeVectorTrails: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final partialPack = container
          .read(offlinePackManagerProvider)
          .packForRoute(route.id);
      expect(partialPack, isNotNull);
      expect(partialPack!.status, OfflinePackStatus.partial);
      expect(partialPack.errorMessage, isNotNull);
      expect((await routesDao.getRouteById(route.id))?.isOfflineReady, isFalse);

      // Now network recovers -> retry completes to ready
      shouldFailSecondBox = false;
      await manager.retryOrRefreshPack(partialPack);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final readyPack = container
          .read(offlinePackManagerProvider)
          .packForRoute(route.id);
      expect(readyPack?.status, OfflinePackStatus.ready);
      expect((await routesDao.getRouteById(route.id))?.isOfflineReady, isTrue);
    },
  );
}
