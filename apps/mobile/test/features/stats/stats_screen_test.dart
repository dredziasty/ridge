import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/stats/model/stats_models.dart';
import 'package:ridge_mobile/features/stats/screens/stats_screen.dart';
import 'package:ridge_mobile/features/stats/state/stats_controller.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _SpyStatsController extends StatsController {
  _SpyStatsController(this._initial);

  final StatsState _initial;
  int? selectedYear;
  StatsScope? selectedScope;
  int clearFiltersCalls = 0;

  @override
  StatsState build() => _initial;

  @override
  Future<void> setYear(int? nextYear) async {
    selectedYear = nextYear;
  }

  @override
  Future<void> setScope(StatsScope nextScope) async {
    selectedScope = nextScope;
  }

  @override
  Future<void> clearFilters() async {
    clearFiltersCalls++;
  }

  @override
  Future<void> refresh({bool silent = false, int? expectedSeq}) async {}
}

RouteStats _populatedStats() {
  return const RouteStats(
    scope: StatsScope.all,
    year: null,
    hasSharedRoutes: true,
    availableYears: [2026, 2025],
    undatedCount: 2,
    totals: StatsTotals(
      tripCount: 14,
      ownedCount: 10,
      sharedCount: 4,
      totalDistanceKm: 215.4,
      avgDistanceKm: 15.4,
      totalAscentM: 11200,
      avgAscentM: 800,
      totalDescentM: 10900,
      totalGotPoints: 327,
      totalEstimatedMinutes: 4120,
    ),
    timelineGranularity: TimelineGranularity.year,
    timeline: [
      TimelineBucket(
        key: '2025',
        label: '2025',
        tripCount: 5,
        distanceKm: 75.0,
        ascentM: 4100,
      ),
      TimelineBucket(
        key: '2026',
        label: '2026',
        tripCount: 7,
        distanceKm: 112.4,
        ascentM: 6100,
      ),
    ],
    records: RouteRecords(
      longestDistance: RouteRecord(
        routeId: 'r-long',
        routeName: 'Główny Szlak Beskidzki',
        tripDate: '2026-07-12',
        value: 34.8,
      ),
      biggestAscent: RouteRecord(
        routeId: 'r-asc',
        routeName: 'Rysy z Palenicy',
        tripDate: '2026-08-03',
        value: 1680,
      ),
      highestElevation: RouteRecord(
        routeId: 'r-high',
        routeName: 'Rysy',
        tripDate: '2026-08-03',
        value: 2499,
      ),
      steepestClimb: RouteRecord(
        routeId: 'r-steep',
        routeName: 'Świnica',
        value: 132,
      ),
    ),
    tags: [
      TagStat(tag: 'Tatry', tripCount: 8, distanceKm: 130.0, ascentM: 7400),
      TagStat(tag: 'Beskidy', tripCount: 6, distanceKm: 85.4, ascentM: 3800),
    ],
  );
}

RouteStats _emptyStats() {
  return const RouteStats(
    scope: StatsScope.all,
    year: null,
    hasSharedRoutes: false,
    availableYears: [],
    undatedCount: 0,
    totals: StatsTotals(
      tripCount: 0,
      ownedCount: 0,
      sharedCount: 0,
      totalDistanceKm: 0,
      avgDistanceKm: 0,
      totalAscentM: 0,
      avgAscentM: null,
      totalDescentM: 0,
      totalGotPoints: 0,
      totalEstimatedMinutes: 0,
    ),
    timelineGranularity: TimelineGranularity.year,
    timeline: [],
    records: RouteRecords(),
    tags: [],
  );
}

Widget _wrapStats({
  required _SpyStatsController spy,
  required ThemeData theme,
  double textScale = 1.0,
  List<String>? pushedRoutes,
}) {
  final router = GoRouter(
    initialLocation: '/stats',
    routes: [
      GoRoute(path: '/stats', builder: (_, _) => const StatsScreen()),
      GoRoute(
        path: '/routes/:id',
        builder: (_, state) {
          pushedRoutes?.add(state.pathParameters['id']!);
          return Scaffold(body: Text('Route ${state.pathParameters['id']}'));
        },
      ),
      GoRoute(
        path: '/map',
        builder: (_, _) => const Scaffold(body: Text('Map')),
      ),
    ],
  );
  return ProviderScope(
    key: ValueKey(spy),
    overrides: [statsControllerProvider.overrideWith(() => spy)],
    child: MaterialApp.router(
      theme: theme,
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  );
}

void main() {
  testWidgets('StatsScreen renders loading skeleton cleanly', (tester) async {
    final spy = _SpyStatsController(const StatsState(isInitialLoading: true));
    await tester.pumpWidget(_wrapStats(spy: spy, theme: RidgeTheme.dark()));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Statystyki'), findsOneWidget);
    expect(find.byType(RidgeSkeletonBox), findsNWidgets(3));
  });

  testWidgets('StatsScreen renders empty & filtered-empty states', (
    tester,
  ) async {
    final emptySpy = _SpyStatsController(
      StatsState(isInitialLoading: false, stats: _emptyStats()),
    );
    await tester.pumpWidget(
      _wrapStats(spy: emptySpy, theme: RidgeTheme.dark()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brak wycieczek'), findsOneWidget);
    expect(find.text('Otwórz mapę'), findsOneWidget);

    final filteredSpy = _SpyStatsController(
      StatsState(
        scope: StatsScope.shared,
        year: 2026,
        isInitialLoading: false,
        stats: _emptyStats(),
      ),
    );
    await tester.pumpWidget(
      _wrapStats(spy: filteredSpy, theme: RidgeTheme.light()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brak tras dla wybranych filtrów.'), findsOneWidget);
    await tester.tap(find.text('Wyczyść filtry'));
    await tester.pumpAndSettle();
    expect(filteredSpy.clearFiltersCalls, 1);
  });

  testWidgets(
    'StatsScreen renders KPIs, drillable bar chart, tappable records, and tags in dark, light, 1.3x, and tablet',
    (tester) async {
      for (final cfg in [
        (size: const Size(390, 844), theme: RidgeTheme.dark(), scale: 1.3),
        (size: const Size(412, 915), theme: RidgeTheme.light(), scale: 1.3),
        (size: const Size(840, 1100), theme: RidgeTheme.dark(), scale: 1.0),
      ]) {
        tester.view.physicalSize = cfg.size;
        tester.view.devicePixelRatio = 1.0;

        final pushed = <String>[];
        final spy = _SpyStatsController(
          StatsState(
            isInitialLoading: false,
            isShowingOfflineCache: cfg.scale == 1.3,
            stats: _populatedStats(),
          ),
        );

        await tester.pumpWidget(
          _wrapStats(
            spy: spy,
            theme: cfg.theme,
            textScale: cfg.scale,
            pushedRoutes: pushed,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('14'), findsOneWidget);
        expect(find.text('215.4 km'), findsOneWidget);
        expect(find.text('327 pkt'), findsOneWidget);
        expect(find.text('2 bez daty'), findsOneWidget);
        expect(find.text('Rekordy'), findsOneWidget);
        expect(find.text('Tagi'), findsOneWidget);

        // Tap year bar 2026 to drill down into monthly view.
        await tester.tap(find.text('2026'));
        await tester.pumpAndSettle();
        expect(spy.selectedYear, 2026);

        // Tap a record row to navigate to RouteDetailScreen.
        await tester.ensureVisible(find.text('Główny Szlak Beskidzki'));
        await tester.tap(find.text('Główny Szlak Beskidzki'));
        await tester.pumpAndSettle();
        expect(pushed, contains('r-long'));
      }
      tester.view.reset();
    },
  );
}
