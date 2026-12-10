import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/navigation/model/navigation_models.dart';
import 'package:ridge_mobile/features/navigation/widgets/live_elevation_sheet.dart';
import 'package:ridge_mobile/features/navigation/widgets/nav_hud_bar.dart';
import 'package:ridge_mobile/features/navigation/widgets/off_route_banner.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

Widget _wrapWidget(
  Widget child, {
  required ThemeData theme,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: theme,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    ),
  );
}

void main() {
  final sampleProgress = NavProgress(
    distanceDoneM: 3200,
    distanceRemainingM: 6400,
    totalDistanceM: 9600,
    remainingAscentM: 420,
    remainingDescentM: 180,
    estimatedRemainingMinutes: 105,
    eta: DateTime(2026, 8, 15, 14, 35),
    nearestCoord: const GeoCoord(lon: 20.01, lat: 49.25),
    crossTrackMeters: 4.0,
    hasGpsFix: true,
    currentElevationM: 1240,
    nextPoi: const NextPoiProgress(
      place: RouteProfilePlace(
        id: 'poi-1',
        name: 'Turbacz',
        kind: 'peak',
        elevationM: 1310,
        lon: 20.11,
        lat: 49.54,
        routeDistanceM: 5600,
      ),
      distanceAheadM: 2400,
      ascentAheadM: 310,
      estimatedMinutesAhead: 45,
    ),
  );

  testWidgets(
    'NavHudBar renders cleanly in dark, light, and 1.3x text scale without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var wakeToggled = 0;
      var stopped = 0;

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        for (final scale in [1.0, 1.3]) {
          await tester.pumpWidget(
            _wrapWidget(
              NavHudBar(
                progress: sampleProgress,
                isWakeLockEnabled: true,
                onToggleWakeLock: () => wakeToggled++,
                onStopNavigation: () => stopped++,
              ),
              theme: theme,
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('6.4 km'), findsOneWidget);
          expect(find.text('420 m'), findsOneWidget);
          expect(find.text('1 h 45 min'), findsOneWidget);
          expect(find.text('ETA 14:35'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }

      await tester.tap(find.byTooltip('Wyłącz podtrzymanie ekranu'));
      await tester.tap(find.byTooltip('Zakończ nawigację'));
      expect(wakeToggled, 1);
      expect(stopped, 1);
    },
  );

  testWidgets(
    'OffRouteBanner renders return distance and mute toggle in dark, light, and 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var mutedTaps = 0;
      var focusTaps = 0;
      const offRoute = OffRouteState(
        isOffRoute: true,
        distanceMeters: 68,
        returnBearingDegrees: 135,
        nearestRouteCoord: GeoCoord(lon: 20.01, lat: 49.25),
      );

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        for (final scale in [1.0, 1.3]) {
          await tester.pumpWidget(
            _wrapWidget(
              OffRouteBanner(
                offRoute: offRoute,
                userHeadingDegrees: 45,
                onToggleMute: () => mutedTaps++,
                onTapFocusReturn: () => focusTaps++,
              ),
              theme: theme,
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Poza trasą'), findsOneWidget);
          expect(find.text('68 m do szlaku'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }

      await tester.tap(find.byTooltip('Wycisz wibracje poza trasą'));
      await tester.tap(find.text('Poza trasą'));
      expect(mutedTaps, 1);
      expect(focusTaps, 1);
    },
  );

  testWidgets(
    'LiveElevationSheet expands and triggers split-scrubbing drag & release snap-back',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const profile = <ElevationSample>[
        ElevationSample(distanceM: 0, elevationM: 800),
        ElevationSample(distanceM: 4800, elevationM: 1200),
        ElevationSample(distanceM: 9600, elevationM: 1310),
      ];
      final scrubValues = <double?>[];

      await tester.pumpWidget(
        _wrapWidget(
          LiveElevationSheet(
            routeName: 'Szlak na Turbacz',
            profile: profile,
            places: [sampleProgress.nextPoi!.place],
            totalCoordsDistanceM: 9600,
            progress: sampleProgress,
            scrubPreview: null,
            isExpanded: true,
            onToggleExpanded: () {},
            onScrubChanged: scrubValues.add,
          ),
          theme: RidgeTheme.dark(),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Turbacz'), findsOneWidget);
      expect(find.text('2.4 km'), findsOneWidget);
      expect(find.text('310 m'), findsOneWidget);

      final chartFinder = find.bySemanticsLabel(
        'Interaktywny profil wysokości nawigacji',
      );
      expect(chartFinder, findsOneWidget);

      await tester.drag(chartFinder, const Offset(80, 0));
      await tester.pumpAndSettle();

      // Drag emits live scrub values and releasing snaps back with `null`.
      expect(scrubValues.any((v) => v != null), isTrue);
      expect(scrubValues.last, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
