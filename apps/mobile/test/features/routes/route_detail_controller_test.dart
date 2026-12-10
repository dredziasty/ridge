import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/api/places_api.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/routes/api/routes_api.dart';
import 'package:ridge_mobile/features/routes/model/route_detail_models.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/state/route_cache_mapper.dart';
import 'package:ridge_mobile/features/routes/state/route_detail_controller.dart';
import 'package:ridge_mobile/features/routes/state/routes_list_controller.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/api/realtime_client.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/db/daos/routes_dao.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._state);

  final AuthState _state;

  @override
  AuthState build() => _state;
}

class _FakeRealtimeClient extends RealtimeClient {
  _FakeRealtimeClient() : super(clientId: 'test_client');

  final _ctrl = StreamController<RealtimeEvent>.broadcast();

  @override
  Stream<RealtimeEvent> get events => _ctrl.stream;

  void emit(RealtimeEvent event) => _ctrl.add(event);

  @override
  void dispose() {
    unawaited(_ctrl.close());
    super.dispose();
  }
}

class _FakeRoutesApi implements RoutesApi {
  SavedRoute? detailResponse;
  ApiError? detailError;
  RouteSummary? metaResponse;
  RouteSummary? statsResponse;
  RouteSummary? copyResponse;
  bool deletedCalled = false;
  bool leftCalled = false;
  List<RouteShare> shares = const [];
  List<PeerUser> peers = const [];

  @override
  Future<List<RouteSummary>> fetchRoutes() async => const [];

  @override
  Future<Map<String, int>> fetchPhotoCounts() async => const {};

  @override
  Future<SavedRoute> fetchRouteDetail(String routeId) async {
    if (detailError != null) throw detailError!;
    return detailResponse!;
  }

  @override
  Future<RouteSummary> createRoute(CreateRouteRequestDto request) async =>
      detailResponse!.summary;

  @override
  Future<RouteSummary> createRouteFromRawPayload(
    Map<String, dynamic> payload,
  ) async => detailResponse!.summary;

  @override
  Future<RouteSummary> updateRouteMeta(
    String routeId,
    UpdateRouteMetaPatch patch,
  ) async {
    return metaResponse!;
  }

  @override
  Future<RouteSummary> setRouteStatsExclusion(
    String routeId, {
    required bool excludeFromStats,
  }) async {
    return statsResponse!;
  }

  @override
  Future<RouteSummary> copyRoute(String routeId, {String? name}) async {
    return copyResponse!;
  }

  @override
  Future<void> deleteRoute(String routeId) async {
    deletedCalled = true;
  }

  @override
  Future<List<RouteShare>> listRouteShares(String routeId) async => shares;

  @override
  Future<RouteShare> upsertRouteShare(
    String routeId, {
    required String userId,
    required RouteSharePermission permission,
  }) async {
    return RouteShare(
      userId: userId,
      username: 'anna',
      displayName: 'Anna Nowak',
      permission: permission,
      createdAt: '2026-10-01T10:00:00Z',
    );
  }

  @override
  Future<void> deleteRouteShare(String routeId, String targetUserId) async {}

  @override
  Future<void> leaveSharedRoute(String routeId) async {
    leftCalled = true;
  }

  @override
  Future<List<PeerUser>> listPeerUsers() async => peers;
}

class _FakePlacesApi implements PlacesApi {
  List<RouteProfilePlace> alongRouteResponse = const [];

  @override
  Future<List<RouteProfilePlace>> fetchPlacesAlongRoute(
    List<GeoCoord> coords, {
    double radiusM = 100.0,
    int limit = 16,
  }) async {
    return alongRouteResponse;
  }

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

SavedRoute _sampleSavedRoute({
  String id = 'r-1',
  String name = 'Rysy z Morskiego Oka',
  RouteAccessRole role = RouteAccessRole.owner,
  bool excludeFromStats = false,
}) {
  return SavedRoute(
    summary: RouteSummary(
      id: id,
      name: name,
      distanceKm: 10.0,
      ascentM: 1000,
      createdAt: '2026-08-14T10:00:00Z',
      tripDate: '2026-08-14',
      tags: const ['Tatry'],
      accessRole: role,
      excludeFromStats: excludeFromStats,
    ),
    waypoints: const [
      GeoCoord(lon: 20.07, lat: 49.20),
      GeoCoord(lon: 20.09, lat: 49.18),
    ],
    routeCoords: const [
      GeoCoord(lon: 20.07, lat: 49.20),
      GeoCoord(lon: 20.08, lat: 49.19),
      GeoCoord(lon: 20.09, lat: 49.18),
    ],
    elevationProfile: const [
      ElevationSample(distanceM: 0, elevationM: 1400),
      ElevationSample(distanceM: 5000, elevationM: 2400),
      ElevationSample(distanceM: 10000, elevationM: 1500),
    ],
  );
}

const _samplePlace = RouteProfilePlace(
  id: 'p-1',
  name: 'Rysy',
  kind: 'peak',
  elevationM: 2499,
  lon: 20.088,
  lat: 49.179,
  routeDistanceM: 5000,
  priorityRank: 0,
);

void main() {
  test(
    'DTOs parse SavedRoute, RouteShare, PeerUser, and RouteProfilePlace',
    () {
      final saved = SavedRouteDto.fromJson({
        'id': 'r-10',
        'name': 'Świnica',
        'distance_km': 14.2,
        'created_at': '2026-09-01T08:00:00Z',
        'ascent_m': 1120,
        'tags': ['Tatry'],
        'access_role': 'editor',
        'waypoints': [
          [20.0, 49.2],
        ],
        'route_coords': [
          [20.0, 49.2],
          [20.01, 49.21],
        ],
        'elevation_profile': [
          {'distance_m': 0, 'elevation_m': 1200},
          {'distance_m': 14200, 'elevation_m': 2301},
        ],
      }).toDomain();

      expect(saved.id, 'r-10');
      expect(saved.accessRole, RouteAccessRole.editor);
      expect(saved.canEdit, isTrue);
      expect(saved.isOwner, isFalse);
      expect(saved.routeCoords.length, 2);
      expect(saved.elevationProfile?.length, 2);

      final share = RouteShareDto.fromJson({
        'user_id': 'u-2',
        'username': 'marek',
        'display_name': 'Marek K',
        'permission': 'viewer',
        'created_at': '2026-09-02T10:00:00Z',
      }).toDomain();
      expect(share.permission, RouteSharePermission.viewer);
      expect(share.effectiveName, 'Marek K');

      final peer = PeerUserDto.fromJson({
        'id': 'u-2',
        'username': 'marek',
        'display_name': '',
      }).toDomain();
      expect(peer.effectiveName, 'marek');

      final poi = RouteProfilePlaceDto.fromJson({
        'id': 'n-1',
        'name': 'Morskie Oko',
        'kind': 'hut',
        'elevation_m': 1410,
        'lon': 20.071,
        'lat': 49.201,
        'route_distance_m': 1200,
        'distance_to_route_m': 35,
        'importance': 3,
        'priority_rank': 1,
      }).toDomain();
      expect(poi.polishKindLabel, 'Schronisko');
      expect(poi.elevationM, 1410);
    },
  );

  group('RouteDetailController', () {
    late AppDatabase db;
    late RoutesDao dao;
    late _FakeRoutesApi routesApi;
    late _FakePlacesApi placesApi;
    late _FakeRealtimeClient realtime;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      dao = RoutesDao(db);
      routesApi = _FakeRoutesApi();
      placesApi = _FakePlacesApi();
      realtime = _FakeRealtimeClient();
    });

    tearDown(() async {
      realtime.dispose();
      await db.close();
    });

    ProviderContainer makeContainer({
      ConnectionMode connectionMode = ConnectionMode.online,
    }) {
      return ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          routesDaoProvider.overrideWithValue(dao),
          routesApiProvider.overrideWithValue(routesApi),
          placesApiProvider.overrideWithValue(placesApi),
          realtimeClientProvider.overrideWithValue(realtime),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              AuthState(
                status: AuthStatus.authenticated,
                connectionMode: connectionMode,
              ),
            ),
          ),
        ],
      );
    }

    test(
      'fetches detail and along-route POIs online, persists to Drift, and computes GOT/Naismith',
      () async {
        routesApi.detailResponse = _sampleSavedRoute();
        placesApi.alongRouteResponse = const [_samplePlace];

        final container = makeContainer();
        addTearDown(container.dispose);

        final sub = container.listen(
          routeDetailControllerProvider('r-1'),
          (_, _) {},
        );
        addTearDown(sub.close);

        await container
            .read(routeDetailControllerProvider('r-1').notifier)
            .loadInitial();

        final state = container.read(routeDetailControllerProvider('r-1'));
        expect(state.route?.name, 'Rysy z Morskiego Oka');
        expect(state.places.length, 1);
        expect(state.places.first.name, 'Rysy');
        expect(state.elevationStats?.gotPoints, 20);
        expect(state.isShowingOfflineCache, isFalse);

        // Verify persisted into Drift SQLite for offline restart
        final cachedRow = await dao.getRouteById('r-1');
        expect(cachedRow?.geometryJson, isNotNull);
        expect(cachedRow?.elevationProfileJson, isNotNull);
        final cachedPlaces = await dao.listRoutePlaces('r-1');
        expect(cachedPlaces.single.name, 'Rysy');
      },
    );

    test(
      'hydrates cached geometry and POIs offline when network fails',
      () async {
        await dao.upsertRouteDetail(
          savedRouteToDetailCompanion(_sampleSavedRoute()),
        );
        await dao.replaceRoutePlaces('r-1', [
          routePlaceToCompanion('r-1', _samplePlace),
        ]);
        routesApi.detailError = const NetworkApiError(message: 'offline');

        final container = makeContainer(
          connectionMode: ConnectionMode.offlineCached,
        );
        addTearDown(container.dispose);
        final sub = container.listen(
          routeDetailControllerProvider('r-1'),
          (_, _) {},
        );
        addTearDown(sub.close);

        await container
            .read(routeDetailControllerProvider('r-1').notifier)
            .loadInitial();

        final state = container.read(routeDetailControllerProvider('r-1'));
        expect(state.route?.hasGeometry, isTrue);
        expect(state.route?.hasElevationProfile, isTrue);
        expect(state.places.single.name, 'Rysy');
        expect(state.isShowingOfflineCache, isTrue);
        expect(state.errorMessage, isNull);
      },
    );

    test(
      'updates metadata, stats exclusion, and removes route on delete',
      () async {
        routesApi.detailResponse = _sampleSavedRoute();
        routesApi.metaResponse = _sampleSavedRoute(name: 'Rysy — zima').summary;
        routesApi.statsResponse = _sampleSavedRoute(
          name: 'Rysy — zima',
          excludeFromStats: true,
        ).summary;

        final container = makeContainer();
        addTearDown(container.dispose);
        final sub = container.listen(
          routeDetailControllerProvider('r-1'),
          (_, _) {},
        );
        addTearDown(sub.close);
        final listSub = container.listen(
          routesListControllerProvider,
          (_, _) {},
        );
        addTearDown(listSub.close);

        final notifier = container.read(
          routeDetailControllerProvider('r-1').notifier,
        );
        await notifier.loadInitial();

        await notifier.updateMeta(
          const UpdateRouteMetaPatch(name: 'Rysy — zima'),
        );
        expect(
          container.read(routeDetailControllerProvider('r-1')).route?.name,
          'Rysy — zima',
        );

        await notifier.setExcludeFromStats(true);
        expect(
          container
              .read(routeDetailControllerProvider('r-1'))
              .route
              ?.summary
              .excludeFromStats,
          isTrue,
        );

        await notifier.deleteRoute();
        expect(routesApi.deletedCalled, isTrue);
        expect(
          container.read(routeDetailControllerProvider('r-1')).isDeleted,
          isTrue,
        );
        expect(await dao.getRouteById('r-1'), isNull);
      },
    );
  });
}
