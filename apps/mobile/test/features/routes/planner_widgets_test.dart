import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/state/route_planner_controller.dart';
import 'package:ridge_mobile/features/routes/widgets/planner_toolbar.dart';
import 'package:ridge_mobile/features/routes/widgets/save_planned_route_sheet.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

void main() {
  testWidgets(
    'PlannerToolbar renders telemetry, toggles elevation preview, and avoids overflow on 360dp at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var undoCount = 0;
      var reverseCount = 0;
      var saveCount = 0;

      const profile = [
        ElevationSample(distanceM: 0, elevationM: 1000),
        ElevationSample(distanceM: 4000, elevationM: 1650),
        ElevationSample(distanceM: 8000, elevationM: 1200),
      ];
      final state = RoutePlannerState(
        isActive: true,
        waypoints: const [
          GeoCoord(lon: 20.0, lat: 49.2),
          GeoCoord(lon: 20.1, lat: 49.25),
        ],
        routeCoords: const [
          GeoCoord(lon: 20.0, lat: 49.2),
          GeoCoord(lon: 20.05, lat: 49.22),
          GeoCoord(lon: 20.1, lat: 49.25),
        ],
        distanceKm: 8.0,
        elevationProfile: profile,
        elevationStats: computeElevationStats(profile),
      );

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: PlannerToolbar(
                  key: ValueKey(theme.brightness),
                  state: state,
                  onUndo: () => undoCount++,
                  onReverse: () => reverseCount++,
                  onClear: () {},
                  onClose: () {},
                  onSave: () => saveCount++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('8.00 km'), findsOneWidget);
        expect(find.text('650\u00A0m'), findsOneWidget);
        expect(find.text('15\u00A0GOT'), findsOneWidget);

        // Verify docked sheet uses top-only hairline border matching LiveElevationSheet
        final shellBox = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byType(PlannerToolbar),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final border = (shellBox.decoration as BoxDecoration).border! as Border;
        expect(border.top, isNot(BorderSide.none));
        expect(border.left, BorderSide.none);
        expect(border.right, BorderSide.none);
        expect(border.bottom, BorderSide.none);

        await tester.tap(find.byTooltip('Pokaż profil'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byTooltip('Ukryj profil'), findsOneWidget);
      }

      await tester.tap(find.byTooltip('Cofnij punkt'));
      await tester.tap(find.byTooltip('Odwróć kierunek'));
      await tester.tap(find.text('Zapisz'));
      await tester.pumpAndSettle();

      expect(undoCount, 1);
      expect(reverseCount, 1);
      expect(saveCount, 1);
    },
  );

  testWidgets('SavePlannedRouteSheet validates empty name and saves payload', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    String? savedName;
    List<String>? savedTags;
    bool? savedExcluded;

    await tester.pumpWidget(
      MaterialApp(
        theme: RidgeTheme.dark(),
        home: Scaffold(
          body: SavePlannedRouteSheet(
            distanceKm: 11.25,
            elevationStats: const ElevationStats(
              ascentM: 720,
              descentM: 700,
              minElevM: 900,
              maxElevM: 1620,
              distanceM: 11250,
              estimatedMinutes: 245,
              gotPoints: 18,
            ),
            onSave:
                ({
                  required String name,
                  required List<String> tags,
                  required String? tripDate,
                  required bool excludeFromStats,
                }) async {
                  savedName = name;
                  savedTags = tags;
                  savedExcluded = excludeFromStats;
                  return RouteSummary(
                    id: 'r-new',
                    name: name,
                    distanceKm: 11.25,
                    createdAt: '2026-08-20T10:00:00Z',
                  );
                },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final saveBtn = find.widgetWithText(RidgePrimaryButton, 'Zapisz trasę');
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();
    expect(find.text('Nazwa trasy nie może być pusta.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Mała Fatra');
    await tester.enterText(find.byType(TextField).last, 'Słowacja');
    final excludeSwitch = find.byType(SwitchListTile);
    await tester.ensureVisible(excludeSwitch);
    await tester.pumpAndSettle();
    await tester.tap(excludeSwitch);
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(savedName, 'Mała Fatra');
    expect(savedTags, const ['Słowacja']);
    expect(savedExcluded, isTrue);
  });
}
