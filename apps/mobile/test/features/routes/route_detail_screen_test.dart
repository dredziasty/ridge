import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/map/state/map_controller.dart';
import 'package:ridge_mobile/features/map/state/offline_pack_manager.dart';
import 'package:ridge_mobile/features/photos/state/photo_upload_queue.dart';
import 'package:ridge_mobile/features/photos/state/route_photos_controller.dart';
import 'package:ridge_mobile/features/routes/model/route_detail_models.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/screens/route_detail_screen.dart';
import 'package:ridge_mobile/features/routes/state/route_detail_controller.dart';
import 'package:ridge_mobile/features/routes/widgets/offline_pack_download_sheet.dart';
import 'package:ridge_mobile/features/routes/widgets/route_actions_section.dart';
import 'package:ridge_mobile/features/routes/widgets/route_elevation_chart.dart';
import 'package:ridge_mobile/features/routes/widgets/route_map_preview.dart';
import 'package:ridge_mobile/features/routes/widgets/route_meta_sheet.dart';
import 'package:ridge_mobile/features/routes/widgets/route_share_sheet.dart';
import 'package:ridge_mobile/shared/geo/corridor_builder.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _TestAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(status: AuthStatus.authenticated);
}

class _TestMapController extends MapViewController {
  @override
  MapViewState build() => const MapViewState();
}

class _TestOfflinePackManager extends OfflinePackManager {
  _TestOfflinePackManager(this._initial);

  final OfflinePacksState _initial;

  @override
  OfflinePacksState build() => _initial;
}

class _TestRouteDetailController extends RouteDetailController {
  _TestRouteDetailController(super.routeId, this._initial);

  final RouteDetailState _initial;

  @override
  RouteDetailState build() => _initial;

  @override
  Future<void> refresh({bool silent = false}) async {}
}

class _TestRoutePhotosController extends RoutePhotosController {
  _TestRoutePhotosController(super.routeId);

  @override
  RoutePhotosState build() =>
      RoutePhotosState(routeId: routeId, isLoading: false);
}

class _TestPhotoUploadQueue extends PhotoUploadQueueController {
  @override
  PhotoQueueState build() => const PhotoQueueState();
}

RouteDetailState _buildState({
  RouteAccessRole role = RouteAccessRole.owner,
  bool isOfflineCache = false,
}) {
  const coords = <GeoCoord>[
    GeoCoord(lon: 20.07, lat: 49.20),
    GeoCoord(lon: 20.08, lat: 49.19),
    GeoCoord(lon: 20.09, lat: 49.18),
  ];
  const profile = <ElevationSample>[
    ElevationSample(distanceM: 0, elevationM: 980),
    ElevationSample(distanceM: 5000, elevationM: 1980),
    ElevationSample(distanceM: 10000, elevationM: 1080),
  ];
  final route = SavedRoute(
    summary: RouteSummary(
      id: 'r-1',
      name: 'Orla Perć z Zawratu',
      distanceKm: 10.0,
      ascentM: 1000,
      createdAt: '2026-08-14T10:00:00Z',
      tripDate: '2026-08-14',
      tags: const ['Tatry', 'Wysokie'],
      accessRole: role,
      ownerDisplayName: 'Anna Nowak',
      sharedWithCount: role == RouteAccessRole.owner ? 1 : 0,
    ),
    routeCoords: coords,
    elevationProfile: profile,
  );

  return RouteDetailState(
    routeId: 'r-1',
    route: route,
    places: const [
      RouteProfilePlace(
        id: 'p-1',
        name: 'Zawrat',
        kind: 'saddle',
        elevationM: 2159,
        lon: 20.01,
        lat: 49.22,
        routeDistanceM: 4800,
        priorityRank: 0,
      ),
      RouteProfilePlace(
        id: 'p-2',
        name: 'Schronisko w Dolinie Pięciu Stawów',
        kind: 'hut',
        elevationM: 1671,
        lon: 20.04,
        lat: 49.21,
        routeDistanceM: 8600,
        priorityRank: 1,
      ),
    ],
    elevationStats: computeElevationStats(profile),
    cumulativeDistancesM: buildCumulativeDistancesM(coords),
    isInitialLoading: false,
    isShowingOfflineCache: isOfflineCache,
  );
}

Widget _wrapScreen({
  Key? scopeKey,
  required RouteDetailState initialState,
  required ThemeData theme,
  double textScale = 1.0,
  OfflinePacksState offlineState = const OfflinePacksState(isLoading: false),
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      authControllerProvider.overrideWith(_TestAuthController.new),
      mapControllerProvider.overrideWith(_TestMapController.new),
      offlinePackManagerProvider.overrideWith(
        () => _TestOfflinePackManager(offlineState),
      ),
      routeMapPreviewBuilderProvider.overrideWithValue(
        (context, props) => Container(
          key: const Key('fake-map-preview'),
          color: context.ridgeTokens.elevated,
        ),
      ),
      routeDetailControllerProvider(initialState.routeId).overrideWith(
        () => _TestRouteDetailController(initialState.routeId, initialState),
      ),
      routePhotosControllerProvider(
        initialState.routeId,
      ).overrideWith(() => _TestRoutePhotosController(initialState.routeId)),
      photoUploadQueueProvider.overrideWith(_TestPhotoUploadQueue.new),
    ],
    child: MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const RouteDetailScreen(routeId: 'r-1'),
    ),
  );
}

void main() {
  testWidgets(
    'RouteDetailScreen renders owner actions, KPIs, elevation chart, and POIs in dark & light at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          _wrapScreen(
            initialState: _buildState(
              role: RouteAccessRole.owner,
              isOfflineCache: true,
            ),
            theme: theme,
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('fake-map-preview')), findsOneWidget);
        expect(find.text('Orla Perć z Zawratu'), findsAtLeastNWidgets(1));
        expect(find.text('Kopia lokalna'), findsOneWidget);
        expect(find.text('Pokaż na mapie'), findsOneWidget);
        expect(find.text('Nawiguj'), findsOneWidget);
        expect(find.text('10.00 km'), findsOneWidget);
        expect(find.text('1000 m'), findsOneWidget);
        expect(find.text('900 m'), findsOneWidget);
        expect(find.text('4 h 25 min'), findsOneWidget);
        expect(find.text('20 pkt'), findsOneWidget);
        expect(find.byType(RouteElevationChart), findsOneWidget);

        // Scroll down to verify POIs and owner-only actions
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();

        expect(find.text('Zawrat'), findsOneWidget);
        expect(find.text('Edytuj szczegóły'), findsOneWidget);
        expect(find.text('Udostępnij'), findsOneWidget);
        expect(find.text('Kopiuj trasę'), findsOneWidget);
        expect(find.text('Usuń trasę'), findsOneWidget);
        expect(find.text('Opuść trasę'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(RouteActionsSection),
            matching: find.byType(Divider),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'RouteDetailScreen restricts viewer actions to settings, copy, and leave',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapScreen(
          initialState: _buildState(role: RouteAccessRole.viewer),
          theme: RidgeTheme.dark(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -700),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ustawienia i statystyki'), findsOneWidget);
      expect(find.text('Udostępnij'), findsNothing);
      expect(find.text('Usuń trasę'), findsNothing);
      expect(find.text('Opuść trasę'), findsOneWidget);
      expect(find.text('Kopiuj trasę'), findsOneWidget);
    },
  );

  testWidgets('RouteMetaSheet allows viewer to toggle stats exclusion only', (
    tester,
  ) async {
    var toggledValue = false;
    const summary = RouteSummary(
      id: 'r-1',
      name: 'Tarnica',
      distanceKm: 11.0,
      createdAt: '2026-08-01T10:00:00Z',
      accessRole: RouteAccessRole.viewer,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: RidgeTheme.dark(),
        home: Scaffold(
          body: RouteMetaSheet(
            summary: summary,
            canEdit: false,
            onSaveMeta: (_) async => summary,
            onToggleExcludeStats: (val) async {
              toggledValue = val;
              return summary;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Zapisz zmiany'), findsNothing);
    expect(find.text('Wyklucz ze statystyk'), findsOneWidget);

    await tester.tap(find.text('Wyklucz ze statystyk'));
    await tester.pumpAndSettle();
    expect(toggledValue, isTrue);
  });

  testWidgets('RouteShareSheet loads peers & shares and adds new share', (
    tester,
  ) async {
    String? sharedPeerId;
    RouteSharePermission? sharedPermission;

    await tester.pumpWidget(
      MaterialApp(
        theme: RidgeTheme.dark(),
        home: Scaffold(
          body: RouteShareSheet(
            routeName: 'Rysy',
            onLoadData: () async => const RouteShareDialogData(
              peers: [
                PeerUser(
                  id: 'u-2',
                  username: 'marek',
                  displayName: 'Marek Kowalski',
                ),
              ],
              shares: [],
            ),
            onUpsertShare: (uid, perm) async {
              sharedPeerId = uid;
              sharedPermission = perm;
              return RouteShare(
                userId: uid,
                username: 'marek',
                displayName: 'Marek Kowalski',
                permission: perm,
                createdAt: '2026-10-01T10:00:00Z',
              );
            },
            onRemoveShare: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trasa jest prywatna.'), findsOneWidget);
    await tester.tap(find.text('Podgląd'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Udostępnij'));
    await tester.pumpAndSettle();

    expect(sharedPeerId, 'u-2');
    expect(sharedPermission, RouteSharePermission.viewer);
    expect(find.text('Marek Kowalski'), findsOneWidget);
  });

  testWidgets(
    'RouteDetailScreen renders offline map states (not downloaded, downloading, ready)',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1. Not downloaded -> shows single compact Pobierz mapę offline action
      await tester.pumpWidget(
        _wrapScreen(
          scopeKey: const ValueKey('offline-none'),
          initialState: _buildState(),
          theme: RidgeTheme.dark(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pobierz mapę offline'), findsOneWidget);

      // 2. Active download -> shows progress bar and Anuluj
      await tester.pumpWidget(
        _wrapScreen(
          scopeKey: const ValueKey('offline-downloading'),
          initialState: _buildState(),
          theme: RidgeTheme.dark(),
          offlineState: const OfflinePacksState(
            isLoading: false,
            activeDownloads: {
              'r-1': OfflineDownloadProgressState(
                packId: 'route_r-1',
                routeId: 'r-1',
                completedBoxes: 1,
                totalBoxes: 4,
                completedTiles: 80,
                estimatedTotalTiles: 320,
                downloadedBytes: 1800 * 1024,
                progress: 0.35,
              ),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mapa offline'), findsOneWidget);
      expect(find.text('35%'), findsOneWidget);
      expect(find.text('Anuluj'), findsOneWidget);

      // 3. Ready -> omits redundant Gotowa pill, shows size, Odśwież, and Usuń
      await tester.pumpWidget(
        _wrapScreen(
          scopeKey: const ValueKey('offline-ready'),
          initialState: _buildState(),
          theme: RidgeTheme.dark(),
          offlineState: OfflinePacksState(
            isLoading: false,
            packs: [
              OfflinePackRecord(
                id: 'route_r-1',
                routeId: 'r-1',
                name: 'Orla Perć z Zawratu',
                basemapId: 'freemap',
                basemapName: 'Freemap Outdoor',
                status: OfflinePackStatus.ready,
                sizeBytes: 6400 * 1024,
                minZoom: 10,
                maxZoom: 15,
                tileCount: 410,
                regionIds: const [1, 2],
                boxes: const [
                  CorridorBox(west: 20.0, south: 49.1, east: 20.1, north: 49.2),
                ],
                downloadedAt: DateTime.utc(2026, 8, 14),
                updatedAt: DateTime.utc(2026, 8, 14),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mapa offline'), findsOneWidget);
      expect(find.text('Gotowa'), findsNothing);
      expect(find.byIcon(Icons.offline_pin_outlined), findsNothing);
      expect(
        find.textContaining('6.3\u00A0MB', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Odśwież'), findsOneWidget);
    },
  );

  testWidgets(
    'OfflinePackDownloadSheet updates tile/MB estimate when zoom level changes',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const basemap = BasemapProvider(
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
      final route = _buildState().route!;
      OfflineDownloadSelection? confirmed;

      await tester.pumpWidget(
        MaterialApp(
          theme: RidgeTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  confirmed =
                      await showModalBottomSheet<OfflineDownloadSelection>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => OfflinePackDownloadSheet(
                          route: route,
                          basemaps: const [basemap],
                          initialBasemap: basemap,
                          trailsAvailable: true,
                        ),
                      );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Pobierz trasę offline'), findsOneWidget);
      expect(find.text('z10\u2011z15 + szlaki z10\u2011z14'), findsOneWidget);

      await tester.tap(find.text('z13'));
      await tester.pumpAndSettle();
      expect(find.text('z10\u2011z13 + szlaki z10\u2011z13'), findsOneWidget);

      await tester.tap(find.textContaining('Pobierz (~'));
      await tester.pumpAndSettle();
      expect(confirmed?.maxZoom, 13);
      expect(confirmed?.basemap.id, 'freemap');
      expect(confirmed?.includeVectorTrails, isTrue);
    },
  );
}
