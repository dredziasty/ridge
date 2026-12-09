import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/routes/api/routes_api.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/state/routes_list_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/api/realtime_client.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/db/daos/routes_dao.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

class _FakeAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: UserProfile(
      id: 'u-1',
      username: 'hiker',
      displayName: 'Jan Góral',
      role: UserRole.user,
    ),
    serverConfig: ServerConfig(
      displayUrl: 'https://ridge.example.com',
      apiBaseUrl: 'https://ridge.example.com/api',
    ),
    connectionMode: ConnectionMode.online,
  );
}

class _FakeRoutesApi extends RoutesApi {
  _FakeRoutesApi({required this.routesHandler, required this.countsHandler})
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  Future<List<RouteSummary>> Function() routesHandler;
  Future<Map<String, int>> Function() countsHandler;

  @override
  Future<List<RouteSummary>> fetchRoutes() => routesHandler();

  @override
  Future<Map<String, int>> fetchPhotoCounts() => countsHandler();
}

class _FakeSocket implements RealtimeSocket {
  final StreamController<Object?> controller =
      StreamController<Object?>.broadcast();

  void push(String raw) => controller.add(raw);

  @override
  Stream<Object?> get messages => controller.stream;

  @override
  void sendText(String payload) {}

  @override
  Future<void> close() => controller.close();
}

void main() {
  test(
    'RoutesApi maps GET /routes and GET /routes/photo-counts DTOs',
    () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) {
        if (options.path.endsWith('/routes/photo-counts')) {
          return ResponseBody.fromString(
            jsonEncode([
              {'route_id': 'r-1', 'count': 4},
            ]),
            200,
            headers: const {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode([
            {
              'id': 'r-1',
              'name': 'Rysy',
              'distance_km': 21.45,
              'created_at': '2026-08-14T18:00:00Z',
              'ascent_m': 1340.0,
              'tags': ['Tatry', 'Lato'],
              'planned_for_print': true,
              'exclude_from_stats': false,
              'print_count': 1,
              'thumbnail_path': 'M5 38L20 10L39 6',
              'trip_date': '2026-08-14',
              'access_role': 'owner',
              'owner_username': 'kamil',
              'owner_display_name': 'Kamil Góral',
              'shared_with_count': 2,
            },
          ]),
          200,
          headers: const {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final client = RidgeApiClient(
        readBaseUrl: () => 'https://ridge.example.com/api',
        readToken: () => 'tok',
        dio: dio,
      );
      final api = RoutesApi(client);

      final routes = await api.fetchRoutes();
      expect(routes, hasLength(1));
      expect(routes.single.formattedDistance, '21.45 km');
      expect(routes.single.formattedAscent, '1340 m');
      expect(routes.single.formattedTripDate, '14.08.2026');
      expect(routes.single.isShared, isTrue);

      final counts = await api.fetchPhotoCounts();
      expect(counts, {'r-1': 4});
    },
  );

  test(
    'RoutesListController serves Drift SQLite cache offline and applies live WS events',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final dao = RoutesDao(db);

      // Seed SQLite cache before controller boot
      await dao.syncRouteSummaries(
        [
          routeSummaryToCompanion(
            const RouteSummary(
              id: 'r-cached',
              name: 'Czerwone Wierchy',
              distanceKm: 16.8,
              ascentM: 1120,
              createdAt: '2026-08-10T10:00:00Z',
              tripDate: '2026-08-10',
              thumbnailPath: 'M6 36L22 14L38 28',
              tags: ['Tatry'],
            ),
            3,
          ),
        ],
        photoCounts: const {'r-cached': 3},
      );

      var isOnline = false;
      const serverName = 'Czerwone Wierchy — nowa nazwa';

      final fakeApi = _FakeRoutesApi(
        routesHandler: () async {
          if (!isOnline) {
            throw const NetworkApiError(message: 'offline');
          }
          return const [
            RouteSummary(
              id: 'r-cached',
              name: serverName,
              distanceKm: 16.8,
              ascentM: 1120,
              createdAt: '2026-08-10T10:00:00Z',
              tripDate: '2026-08-10',
              thumbnailPath: 'M6 36L22 14L38 28',
              tags: ['Tatry'],
            ),
          ];
        },
        countsHandler: () async => const {'r-cached': 3},
      );

      final fakeSocket = _FakeSocket();
      final realtime = RealtimeClient(
        clientId: 'mob_routes_test',
        connector: (_, _) async => fakeSocket,
      );
      addTearDown(realtime.dispose);
      realtime.start(
        apiBaseUrl: 'https://ridge.example.com/api',
        bearerToken: 'tok',
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_FakeAuthController.new),
          routesApiProvider.overrideWithValue(fakeApi),
          realtimeClientProvider.overrideWithValue(realtime),
        ],
      );
      addTearDown(container.dispose);

      // 1. Offline boot serves SQLite cache immediately without erroring out
      await container.read(routesListControllerProvider.notifier).loadInitial();
      final offlineState = container.read(routesListControllerProvider);
      expect(offlineState.routes.single.name, 'Czerwone Wierchy');
      expect(offlineState.routes.single.photoCount, 3);
      expect(offlineState.isShowingOfflineCache, isTrue);
      expect(offlineState.errorMessage, isNull);

      // 2. Come back online and receive WS `route_changed` -> triggers refresh
      isOnline = true;
      fakeSocket.push(
        '{"type":"route_changed","route_id":"r-cached","kind":"meta","actor_user_id":"u2"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 350));

      final onlineState = container.read(routesListControllerProvider);
      expect(onlineState.routes.single.name, 'Czerwone Wierchy — nowa nazwa');
      expect(onlineState.isShowingOfflineCache, isFalse);

      // 3. Receive WS `photo_created` -> increments count immediately
      fakeSocket.push('{"type":"photo_created","route_id":"r-cached"}');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(
        container.read(routesListControllerProvider).routes.single.photoCount,
        4,
      );

      // 4. Receive WS `route_removed` -> deletes locally and empties list
      fakeSocket.push(
        '{"type":"route_removed","route_id":"r-cached","reason":"deleted","actor_user_id":"u2"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(container.read(routesListControllerProvider).routes, isEmpty);
      expect(await dao.listRoutes(), isEmpty);
    },
  );
}
