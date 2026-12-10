import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/routes/api/routes_api.dart';
import 'package:ridge_mobile/features/routes/api/routing_api.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/state/route_planner_controller.dart';
import 'package:ridge_mobile/features/routes/state/routes_list_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/platform/connectivity_adapter.dart';

class _TestAuthController extends AuthController {
  _TestAuthController(this._mode);
  final ConnectionMode _mode;

  @override
  AuthState build() =>
      AuthState(status: AuthStatus.authenticated, connectionMode: _mode);
}

class _TestRoutesListController extends RoutesListController {
  final List<RouteSummary> upserted = <RouteSummary>[];

  @override
  RoutesListState build() => const RoutesListState(isInitialLoading: false);

  @override
  void upsertRouteInList(RouteSummary updated) {
    upserted.add(updated);
  }
}

class _FakeConnectivity implements ConnectivityAdapter {
  _FakeConnectivity(this.transport);
  NetworkTransport transport;

  @override
  Future<NetworkTransport> currentTransport() async => transport;

  @override
  Stream<NetworkTransport> watchTransport() => const Stream.empty();
}

class _FakeRoutingApi extends RoutingApi {
  _FakeRoutingApi()
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  int callCount = 0;

  @override
  Future<RouteSegment> fetchSegment({
    required GeoCoord from,
    required GeoCoord to,
    CancelToken? cancelToken,
  }) async {
    callCount++;
    final baseElev = 1000.0 + (callCount - 1) * 200.0;
    final mid = GeoCoord(
      lon: (from.lon + to.lon) / 2,
      lat: (from.lat + to.lat) / 2,
    );
    return RouteSegment(
      coords: <GeoCoord>[from, mid, to],
      distanceKm: 2.5,
      ascentM: 200,
      elevationProfile: <ElevationSample>[
        ElevationSample(distanceM: 0, elevationM: baseElev),
        ElevationSample(distanceM: 1250, elevationM: baseElev + 120),
        ElevationSample(distanceM: 2500, elevationM: baseElev + 200),
      ],
    );
  }
}

class _FakeRoutesApi extends RoutesApi {
  _FakeRoutesApi()
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  CreateRouteRequestDto? lastCreated;
  bool? lastExcluded;

  @override
  Future<RouteSummary> createRoute(CreateRouteRequestDto request) async {
    lastCreated = request;
    return RouteSummary(
      id: 'planned-1',
      name: request.name,
      distanceKm: request.distanceKm,
      createdAt: '2026-08-15T12:00:00Z',
      tags: request.tags,
      tripDate: request.tripDate,
    );
  }

  @override
  Future<RouteSummary> setRouteStatsExclusion(
    String routeId, {
    required bool excludeFromStats,
  }) async {
    lastExcluded = excludeFromStats;
    return RouteSummary(
      id: routeId,
      name: lastCreated?.name ?? 'Planned',
      distanceKm: lastCreated?.distanceKm ?? 0,
      createdAt: '2026-08-15T12:00:00Z',
      excludeFromStats: excludeFromStats,
    );
  }
}

void main() {
  test(
    'RoutePlannerController stitches multi-leg routes, caches undo, reverses, and saves source=routed',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final routingApi = _FakeRoutingApi();
      final routesApi = _FakeRoutesApi();
      final routesList = _TestRoutesListController();

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(
            () => _TestAuthController(ConnectionMode.online),
          ),
          connectivityAdapterProvider.overrideWithValue(
            _FakeConnectivity(NetworkTransport.wifi),
          ),
          routingApiProvider.overrideWithValue(routingApi),
          routesApiProvider.overrideWithValue(routesApi),
          routesListControllerProvider.overrideWith(() => routesList),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final planner = container.read(routePlannerControllerProvider.notifier);
      await planner.enterPlanning();
      expect(container.read(routePlannerControllerProvider).isActive, isTrue);

      const p1 = GeoCoord(lon: 20.00, lat: 49.20);
      const p2 = GeoCoord(lon: 20.05, lat: 49.22);
      const p3 = GeoCoord(lon: 20.10, lat: 49.24);

      await planner.addWaypoint(p1);
      expect(routingApi.callCount, 0);

      await planner.addWaypoint(p2);
      expect(routingApi.callCount, 1);
      expect(container.read(routePlannerControllerProvider).distanceKm, 2.5);
      expect(
        container.read(routePlannerControllerProvider).routeCoords.length,
        3,
      );

      await planner.addWaypoint(p3);
      // Only leg p2->p3 fetched; p1->p2 served from cache.
      expect(routingApi.callCount, 2);
      final twoLegState = container.read(routePlannerControllerProvider);
      expect(twoLegState.distanceKm, 5.0);
      // 3 + 3 - 1 deduplicated junction = 5 coords.
      expect(twoLegState.routeCoords.length, 5);
      expect(twoLegState.elevationStats?.ascentM, closeTo(400, 0.1));
      expect(twoLegState.elevationStats?.gotPoints, greaterThan(0));

      // Undo p3 uses cached p1->p2 with zero extra API calls.
      await planner.undoLastWaypoint();
      expect(routingApi.callCount, 2);
      expect(container.read(routePlannerControllerProvider).distanceKm, 2.5);

      // Reverse swaps p1 & p2 and recomputes p2->p1.
      await planner.reverseRoute();
      expect(routingApi.callCount, 3);
      expect(container.read(routePlannerControllerProvider).waypoints, const [
        p2,
        p1,
      ]);

      // Save emits source="routed" and elevation_profile=null for server DEM.
      final created = await planner.savePlannedRoute(
        name: 'Grań Tatr',
        tags: const ['Tatry'],
        tripDate: '2026-08-20',
        excludeFromStats: true,
      );
      expect(created.id, 'planned-1');
      expect(routesApi.lastCreated?.source, 'routed');
      expect(routesApi.lastCreated?.elevationProfile, isNull);
      expect(routesApi.lastCreated?.waypoints, const [p2, p1]);
      expect(routesApi.lastExcluded, isTrue);
      expect(routesList.upserted, hasLength(1));
      expect(container.read(routePlannerControllerProvider).isActive, isFalse);
    },
  );

  test(
    'RoutePlannerController guards cleanly when offline without calling POST /route',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final routingApi = _FakeRoutingApi();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(
            () => _TestAuthController(ConnectionMode.offlineCached),
          ),
          connectivityAdapterProvider.overrideWithValue(
            _FakeConnectivity(NetworkTransport.offline),
          ),
          routingApiProvider.overrideWithValue(routingApi),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final planner = container.read(routePlannerControllerProvider.notifier);
      await planner.enterPlanning();
      final entered = container.read(routePlannerControllerProvider);
      expect(entered.isOfflineBlocked, isTrue);
      expect(entered.errorMessage, offlinePlanningGuardMessage);

      await planner.addWaypoint(const GeoCoord(lon: 20.0, lat: 49.2));
      expect(container.read(routePlannerControllerProvider).waypoints, isEmpty);
      expect(routingApi.callCount, 0);
    },
  );
}
