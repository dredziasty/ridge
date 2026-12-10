import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/stats/api/stats_api.dart';
import 'package:ridge_mobile/features/stats/model/stats_models.dart';
import 'package:ridge_mobile/features/stats/state/stats_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/api/realtime_client.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';

Map<String, dynamic> _sampleStatsPayload({
  String scope = 'all',
  int? year,
  int tripCount = 12,
  double totalDistanceKm = 184.6,
}) {
  return <String, dynamic>{
    'scope': scope,
    'year': year,
    'has_shared_routes': true,
    'available_years': [2026, 2025],
    'undated_count': 2,
    'totals': {
      'trip_count': tripCount,
      'owned_count': 9,
      'shared_count': 3,
      'total_distance_km': totalDistanceKm,
      'avg_distance_km': 15.38,
      'total_ascent_m': 9450.0,
      'avg_ascent_m': 787.5,
      'total_descent_m': 9200.0,
      'total_got_points': 279,
      'total_estimated_minutes': 3425,
    },
    'timeline_granularity': year == null ? 'year' : 'month',
    'timeline': year == null
        ? [
            {
              'key': '2025',
              'label': '2025',
              'trip_count': 4,
              'distance_km': 60.2,
              'ascent_m': 3100.0,
            },
            {
              'key': '2026',
              'label': '2026',
              'trip_count': 6,
              'distance_km': 98.4,
              'ascent_m': 5200.0,
            },
          ]
        : [
            {
              'key': '$year-07',
              'label': 'Lip',
              'trip_count': 3,
              'distance_km': 52.0,
              'ascent_m': 2800.0,
            },
          ],
    'records': {
      'longest_distance': {
        'route_id': 'r-long',
        'route_name': 'Główny Szlak Beskidzki',
        'trip_date': '2026-07-12',
        'value': 34.8,
      },
      'biggest_ascent': {
        'route_id': 'r-asc',
        'route_name': 'Rysy z Palenicy',
        'trip_date': '2026-08-03',
        'value': 1680.0,
      },
      'highest_elevation': {
        'route_id': 'r-high',
        'route_name': 'Rysy',
        'trip_date': '2026-08-03',
        'value': 2499.0,
      },
      'steepest_climb': {
        'route_id': 'r-steep',
        'route_name': 'Świnica',
        'trip_date': null,
        'value': 132.0,
      },
    },
    'tags': [
      {
        'tag': 'Tatry',
        'trip_count': 5,
        'distance_km': 92.4,
        'ascent_m': 5600.0,
      },
      {
        'tag': 'Beskidy',
        'trip_count': 7,
        'distance_km': 92.2,
        'ascent_m': 3850.0,
      },
    ],
  };
}

class _TestAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    connectionMode: ConnectionMode.online,
  );
}

class _FakeStatsApi extends StatsApi {
  _FakeStatsApi()
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  bool failNetwork = false;
  int fetchCount = 0;
  final List<({StatsScope scope, int? year})> requests = [];

  @override
  Future<({RouteStats stats, String rawJson})> fetchStats({
    required StatsScope scope,
    int? year,
  }) async {
    fetchCount++;
    requests.add((scope: scope, year: year));
    if (failNetwork) {
      throw const NetworkApiError(message: 'offline');
    }
    final payload = _sampleStatsPayload(
      scope: scope.wireValue,
      year: year,
      tripCount: year == 2026 ? 6 : 12,
      totalDistanceKm: year == 2026 ? 98.4 : 184.6,
    );
    final dto = RouteStatsResponseDto.fromJson(payload);
    return (stats: dto.toDomain(), rawJson: dto.encodeForCache());
  }
}

class _FakeRealtimeSocket implements RealtimeSocket {
  final StreamController<Object?> controller =
      StreamController<Object?>.broadcast();

  @override
  Stream<Object?> get messages => controller.stream;

  @override
  void sendText(String data) {}

  @override
  Future<void> close() => controller.close();
}

void main() {
  test('RouteStatsResponseDto maps every field matching server stats_dto', () {
    final dto = RouteStatsResponseDto.fromJson(_sampleStatsPayload());
    final domain = dto.toDomain();

    expect(domain.scope, StatsScope.all);
    expect(domain.hasSharedRoutes, isTrue);
    expect(domain.availableYears, const [2026, 2025]);
    expect(domain.undatedCount, 2);
    expect(domain.totals.tripCount, 12);
    expect(domain.totals.totalGotPoints, 279);
    expect(domain.totals.totalEstimatedMinutes, 3425);
    expect(domain.timelineGranularity, TimelineGranularity.year);
    expect(domain.timeline, hasLength(2));
    expect(domain.records.longestDistance?.routeId, 'r-long');
    expect(domain.records.highestElevation?.value, 2499.0);
    expect(domain.tags, hasLength(2));

    final roundTripped = tryDecodeRouteStatsCache(dto.encodeForCache());
    expect(roundTripped?.totals.totalDistanceKm, closeTo(184.6, 1e-6));
  });

  test('Stats Polish formatters and tag sorting match apps/web parity', () {
    expect(formatStatsInteger(16420), '16\u00A0420');
    expect(formatStatsKm(1240.5), '1\u00A0240.5 km');
    expect(formatStatsSignedAscent(1680), '+1\u00A0680 m');
    expect(formatStatsSignedDescent(920), '-920 m');
    expect(formatStatsDuration(45), '45 min');
    expect(formatStatsDuration(120), '2 h');
    expect(formatStatsDuration(135), '2 h 15 min');
    expect(formatStatsDuration(6050), '100 h');
    expect(formatStatsTripsCount(1), '1 wycieczka');
    expect(formatStatsTripsCount(3), '3 wycieczki');
    expect(formatStatsTripsCount(5), '5 wycieczek');
    expect(formatStatsTripsCount(22), '22 wycieczki');
    expect(formatStatsDate('2026-08-03'), '03.08.2026');

    const tags = [
      TagStat(tag: 'Beskidy', tripCount: 7, distanceKm: 90, ascentM: 3800),
      TagStat(tag: 'Tatry', tripCount: 5, distanceKm: 92, ascentM: 5600),
    ];
    expect(sortTagStats(tags, StatsMetric.distance).first.tag, 'Tatry');
    expect(sortTagStats(tags, StatsMetric.trips).first.tag, 'Beskidy');
    expect(sortTagStats(tags, StatsMetric.ascent).first.tag, 'Tatry');
  });

  test(
    'StatsController caches snapshots in SQLite, serves offline fallback, and refreshes on WS',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final api = _FakeStatsApi();
      final fakeSocket = _FakeRealtimeSocket();
      final realtime = RealtimeClient(
        clientId: 'mob_stats',
        connector: (_, _) async => fakeSocket,
      );
      realtime.start(
        apiBaseUrl: 'https://ridge.example.com/api',
        bearerToken: 'tok-1',
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          statsApiProvider.overrideWithValue(api),
          realtimeClientProvider.overrideWithValue(realtime),
        ],
      );
      addTearDown(() async {
        container.dispose();
        realtime.dispose();
        await db.close();
      });

      final sub = container.listen(statsControllerProvider, (_, _) {});
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final initial = container.read(statsControllerProvider);
      expect(initial.stats?.totals.tripCount, 12);
      expect(initial.isShowingOfflineCache, isFalse);

      // Filter by year 2026 -> caches separately.
      await container.read(statsControllerProvider.notifier).setYear(2026);
      expect(
        container.read(statsControllerProvider).stats?.totals.tripCount,
        6,
      );

      // Go offline and switch back to all years -> serves cached SQLite snapshot!
      api.failNetwork = true;
      await container.read(statsControllerProvider.notifier).setYear(null);
      final offlineState = container.read(statsControllerProvider);
      expect(offlineState.stats?.totals.tripCount, 12);
      expect(offlineState.isShowingOfflineCache, isTrue);
      expect(offlineState.errorMessage, isNull);

      // Back online -> WS route_changed triggers debounced silent refresh.
      api.failNetwork = false;
      final beforeWs = api.fetchCount;
      fakeSocket.controller.add(
        jsonEncode({
          'type': 'route_changed',
          'route_id': 'r-1',
          'kind': 'created',
          'actor_user_id': 'u-1',
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(api.fetchCount, greaterThan(beforeWs));
    },
  );
}
