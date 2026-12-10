import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/navigation/model/recording_models.dart';
import 'package:ridge_mobile/features/navigation/state/gps_recorder_controller.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/screens/routes_list_screen.dart';
import 'package:ridge_mobile/features/routes/state/routes_list_controller.dart';
import 'package:ridge_mobile/features/routes/widgets/route_card.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _TestRoutesListController extends RoutesListController {
  _TestRoutesListController(this._initial);

  final RoutesListState _initial;

  @override
  RoutesListState build() => _initial;

  @override
  Future<void> refresh({bool silent = false}) async {}
}

class _TestGpsRecorderController extends GpsRecorderController {
  @override
  RecordingState build() => const RecordingState();
}

const _sampleRoutes = <RouteSummary>[
  RouteSummary(
    id: 'r-1',
    name: 'Orla Perć z Zawratu',
    distanceKm: 18.4,
    ascentM: 1420,
    createdAt: '2026-08-14T10:00:00Z',
    tripDate: '2026-08-14',
    thumbnailPath: 'M6 38L16 24L28 18L39 6',
    tags: ['Tatry', 'Wysokie'],
    accessRole: RouteAccessRole.owner,
    photoCount: 6,
    isOfflineReady: true,
    offlinePackSizeBytes: 6553600,
  ),
  RouteSummary(
    id: 'r-2',
    name: 'Tarnica z Wołosatego',
    distanceKm: 11.2,
    ascentM: 610,
    createdAt: '2026-07-05T10:00:00Z',
    tripDate: '2026-07-05',
    thumbnailPath: 'M8 36L22 8L36 36',
    tags: ['Bieszczady'],
    accessRole: RouteAccessRole.viewer,
    ownerUsername: 'anna',
    ownerDisplayName: 'Anna Nowak',
    photoCount: 2,
    isOfflineReady: false,
  ),
];

void main() {
  testWidgets('RoutesListScreen renders loading skeletons on cold empty load', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gpsRecorderControllerProvider.overrideWith(
            _TestGpsRecorderController.new,
          ),
          routesListControllerProvider.overrideWith(
            () => _TestRoutesListController(
              const RoutesListState(isInitialLoading: true),
            ),
          ),
        ],
        child: MaterialApp(
          theme: RidgeTheme.dark(),
          home: const RoutesListScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(RouteCardSkeleton), findsAtLeastNWidgets(3));
  });

  testWidgets(
    'RoutesListScreen renders actionable empty state when no routes',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gpsRecorderControllerProvider.overrideWith(
              _TestGpsRecorderController.new,
            ),
            routesListControllerProvider.overrideWith(
              () => _TestRoutesListController(
                const RoutesListState(isInitialLoading: false),
              ),
            ),
          ],
          child: MaterialApp(
            theme: RidgeTheme.dark(),
            home: const RoutesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Brak zapisanych tras'), findsOneWidget);
      expect(find.text('Odśwież'), findsOneWidget);
    },
  );

  testWidgets(
    'RoutesListScreen renders populated cards, SVG thumbnails, filter chips, and search in dark & light at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(theme.brightness),
            overrides: [
              gpsRecorderControllerProvider.overrideWith(
                _TestGpsRecorderController.new,
              ),
              routesListControllerProvider.overrideWith(
                () => _TestRoutesListController(
                  const RoutesListState(
                    routes: _sampleRoutes,
                    isInitialLoading: false,
                    isShowingOfflineCache: true,
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const RoutesListScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Orla Perć z Zawratu'), findsOneWidget);
        expect(find.text('Tarnica z Wołosatego'), findsOneWidget);
        expect(find.text('Kopia lokalna'), findsOneWidget);
        expect(find.text('18.40 km'), findsOneWidget);
        expect(find.text('1420 m'), findsOneWidget);
        expect(find.byIcon(Icons.north_east_rounded), findsAtLeastNWidgets(2));
        expect(find.text('6'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(RouteCard),
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('6.3\u00A0MB'), findsNothing);
        expect(find.text('Anna Nowak · podgląd'), findsOneWidget);

        // Filter chip: Offline (shows only Orla Perć)
        await tester.tap(find.widgetWithText(FilterChip, 'Offline'));
        await tester.pumpAndSettle();
        expect(find.text('Orla Perć z Zawratu'), findsOneWidget);
        expect(find.text('Tarnica z Wołosatego'), findsNothing);

        // Filter chip: Udostępnione (shows only Tarnica)
        await tester.ensureVisible(
          find.widgetWithText(FilterChip, 'Udostępnione'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilterChip, 'Udostępnione'));
        await tester.pumpAndSettle();
        expect(find.text('Orla Perć z Zawratu'), findsNothing);
        expect(find.text('Tarnica z Wołosatego'), findsOneWidget);

        // Filter chip: Wszystkie + search query
        await tester.ensureVisible(
          find.widgetWithText(FilterChip, 'Wszystkie'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilterChip, 'Wszystkie'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Bieszczady');
        await tester.pumpAndSettle();
        expect(find.text('Tarnica z Wołosatego'), findsOneWidget);
        expect(find.text('Orla Perć z Zawratu'), findsNothing);

        expect(tester.takeException(), isNull);
      }
    },
  );
}
