import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/api/places_api.dart';
import 'package:ridge_mobile/features/map/api/tiles_api.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/map/screens/map_screen.dart';
import 'package:ridge_mobile/features/map/state/map_controller.dart';
import 'package:ridge_mobile/features/map/widgets/layer_selector_sheet.dart';
import 'package:ridge_mobile/features/map/widgets/map_libre_canvas.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/platform/location_adapter.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController([this._initial]);

  final AuthState? _initial;

  @override
  AuthState build() =>
      _initial ??
      const AuthState(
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

  void emit(AuthState next) => state = next;
}

class _FakeTilesApi extends TilesApi {
  _FakeTilesApi(this.config)
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  MapConfig config;
  int fetchCalls = 0;

  @override
  Future<MapConfig> fetchMapConfig() async {
    fetchCalls++;
    return config;
  }
}

class _FakePlacesApi extends PlacesApi {
  _FakePlacesApi({this.recent = const [], this.results = const []})
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  final List<PlaceResult> recent;
  final List<PlaceResult> results;
  final List<PlaceResult> recorded = <PlaceResult>[];

  @override
  Future<List<PlaceResult>> listRecentPlaces() async => recent;

  @override
  Future<PlaceSearchResult> searchPlaces(String query, {int limit = 10}) async {
    final lower = query.toLowerCase();
    return PlaceSearchResult(
      indexed: true,
      items: results
          .where((p) => p.name.toLowerCase().contains(lower))
          .toList(growable: false),
    );
  }

  @override
  Future<void> recordRecentPlace(PlaceResult place) async {
    recorded.add(place);
  }

  @override
  Future<void> deleteRecentPlace(String placeId) async {}

  @override
  Future<void> clearRecentPlaces() async {}
}

class _FakeLocationAdapter implements LocationAdapter {
  _FakeLocationAdapter({this.currentFix});

  LocationPermissionState permission = LocationPermissionState.granted;
  LocationFix? currentFix;
  final StreamController<LocationFix> _fixes =
      StreamController<LocationFix>.broadcast();

  void emitFix(LocationFix fix) => _fixes.add(fix);

  Future<void> dispose() => _fixes.close();

  @override
  Future<LocationPermissionState> checkPermission() async => permission;

  @override
  Future<LocationPermissionState> requestPermission() async => permission;

  @override
  Future<LocationFix?> getCurrentFix() async => currentFix;

  @override
  Stream<LocationFix> watchFixes() => _fixes.stream;

  @override
  Stream<double> watchHeading() => const Stream<double>.empty();

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;
}

const _testMapConfig = MapConfig(
  basemaps: [
    BasemapProvider(
      id: 'freemap',
      name: 'Freemap Outdoor',
      group: 'Mapy topograficzne',
      kind: BasemapKind.raster,
      url: 'https://outdoor.tiles.freemap.sk/{z}/{x}/{y}',
      tileSize: 256,
      maxZoom: 16,
      attribution: '© Freemap Slovakia',
      enabled: true,
    ),
    BasemapProvider(
      id: 'osm',
      name: 'OpenStreetMap',
      group: 'Standard',
      kind: BasemapKind.raster,
      url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      tileSize: 256,
      maxZoom: 19,
      attribution: '© OpenStreetMap',
      enabled: true,
    ),
  ],
  demUrl: 'https://dem.example/{z}/{x}/{y}.png',
  hikingOverlayUrl: 'https://hiking.example/{z}/{x}/{y}.png',
  mtbOverlayUrl: 'https://mtb.example/{z}/{x}/{y}.png',
  trailsTilesUrl: '/tiles/trails/{z}/{x}/{y}.pbf',
);

const _rysy = PlaceResult(
  id: 'peak:rysy',
  name: 'Rysy',
  kind: 'peak',
  elevationM: 2499,
  lon: 20.088,
  lat: 49.179,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('MapViewController', () {
    test(
      'cycles GPS/compass tracking, handles denied permission, persists layer prefs, and flies to place',
      () async {
        final location = _FakeLocationAdapter(
          currentFix: const LocationFix(
            latitude: 49.25,
            longitude: 19.95,
            headingDegrees: 120,
          ),
        );
        addTearDown(location.dispose);
        final placesApi = _FakePlacesApi();

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authControllerProvider.overrideWith(_FakeAuthController.new),
            tilesApiProvider.overrideWithValue(_FakeTilesApi(_testMapConfig)),
            placesApiProvider.overrideWithValue(placesApi),
            locationAdapterProvider.overrideWithValue(location),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(mapControllerProvider.notifier);
        await controller.loadMapConfig();

        expect(
          container.read(mapControllerProvider).activeBasemap?.id,
          'freemap',
        );
        expect(container.read(mapControllerProvider).trailsAvailable, isTrue);

        // Basemap + trails persistence
        await controller.selectBasemap('osm');
        await controller.setShowVectorTrails(false);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('ridge_map_basemap_id'), 'osm');
        expect(prefs.getBool('ridge_map_show_vector_trails'), isFalse);

        // Tracking mode cycle: free -> followGps -> followCompass -> free
        await controller.cycleTrackingMode();
        expect(
          container.read(mapControllerProvider).trackingMode,
          CameraTrackingMode.followGps,
        );
        expect(
          container.read(mapControllerProvider).flyToRequest?.lat,
          closeTo(49.25, 0.001),
        );

        await controller.cycleTrackingMode();
        expect(
          container.read(mapControllerProvider).trackingMode,
          CameraTrackingMode.followCompass,
        );

        controller.onUserGestureStoppedTracking();
        expect(
          container.read(mapControllerProvider).trackingMode,
          CameraTrackingMode.free,
        );

        // Place selection flies to peak and records recent place
        controller.selectPlace(_rysy);
        final afterSelect = container.read(mapControllerProvider);
        expect(afterSelect.selectedPlace, _rysy);
        expect(afterSelect.flyToRequest?.lon, _rysy.lon);
        expect(afterSelect.flyToRequest?.zoom, 15.5);
        await Future<void>.delayed(Duration.zero);
        expect(placesApi.recorded, [_rysy]);

        // Denied permission shows notice and keeps free mode
        location.permission = LocationPermissionState.deniedForever;
        await controller.cycleTrackingMode();
        expect(
          container.read(mapControllerProvider).trackingMode,
          CameraTrackingMode.free,
        );
        expect(
          container.read(mapControllerProvider).locationNotice,
          contains('ustawieniach'),
        );
      },
    );

    test(
      'reloads map config when auth transitions from offlineCached to online',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        const offlineAuth = AuthState(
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
          connectionMode: ConnectionMode.offlineCached,
        );
        final authCtrl = _FakeAuthController(offlineAuth);
        final tilesApi = _FakeTilesApi(
          MapConfig(
            basemaps: _testMapConfig.basemaps,
            demUrl: _testMapConfig.demUrl,
            hikingOverlayUrl: _testMapConfig.hikingOverlayUrl,
            mtbOverlayUrl: _testMapConfig.mtbOverlayUrl,
            trailsTilesUrl: null,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authControllerProvider.overrideWith(() => authCtrl),
            tilesApiProvider.overrideWithValue(tilesApi),
            placesApiProvider.overrideWithValue(_FakePlacesApi()),
            locationAdapterProvider.overrideWithValue(_FakeLocationAdapter()),
          ],
        );
        addTearDown(container.dispose);

        container.read(mapControllerProvider);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(mapControllerProvider).trailsAvailable, isFalse);

        tilesApi.config = _testMapConfig;
        authCtrl.emit(
          const AuthState(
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
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(mapControllerProvider).trailsAvailable, isTrue);
        expect(tilesApi.fetchCalls, greaterThanOrEqualTo(2));
      },
    );
  });

  group('LayerSelectorSheet & MapScreen widgets', () {
    testWidgets(
      'LayerSelectorSheet renders grouped basemaps and toggles trails cleanly in light & dark at 1.3x',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String? pickedBasemap;
        bool? toggledTrails;
        String? pickedPlanningColor;
        String? pickedDisplayColor;

        for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
          pickedBasemap = null;
          toggledTrails = null;
          pickedPlanningColor = null;
          pickedDisplayColor = null;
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
                body: LayerSelectorSheet(
                  groupedBasemaps: {
                    'Mapy topograficzne': [_testMapConfig.basemaps[0]],
                    'Standard': [_testMapConfig.basemaps[1]],
                  },
                  activeBasemapId: 'freemap',
                  showVectorTrails: true,
                  trailsAvailable: true,
                  isLoading: false,
                  errorMessage: null,
                  onSelectBasemap: (id) => pickedBasemap = id,
                  onToggleVectorTrails: (v) => toggledTrails = v,
                  onRetryLoad: () {},
                  onPlanningColorChanged: (hex) => pickedPlanningColor = hex,
                  onDisplayColorChanged: (hex) => pickedDisplayColor = hex,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Warstwy mapy'), findsOneWidget);
          expect(find.text('Szlaki piesze'), findsOneWidget);
          expect(find.text('Kolory tras'), findsOneWidget);
          expect(find.text('Freemap Outdoor'), findsOneWidget);
          expect(find.text('OpenStreetMap'), findsOneWidget);
          expect(find.text('© Freemap Slovakia'), findsNothing);
          expect(find.text('z16'), findsNothing);

          await tester.ensureVisible(find.byTooltip('Błękit lodowcowy').first);
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Błękit lodowcowy').first);
          await tester.ensureVisible(find.byTooltip('Morski turkus').last);
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Morski turkus').last);
          await tester.pump();
          expect(pickedPlanningColor, '#0ea5e9');
          expect(pickedDisplayColor, '#14b8a6');

          await tester.ensureVisible(find.text('OpenStreetMap'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('OpenStreetMap'));
          await tester.pump();
          expect(pickedBasemap, 'osm');

          await tester.ensureVisible(find.byType(Switch));
          await tester.pumpAndSettle();
          await tester.tap(find.byType(Switch));
          await tester.pump();
          expect(toggledTrails, isFalse);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'LayerSelectorSheet distinguishes loading state from unavailable trails',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: RidgeTheme.dark(),
            home: Scaffold(
              body: LayerSelectorSheet(
                groupedBasemaps: const {},
                activeBasemapId: null,
                showVectorTrails: true,
                trailsAvailable: false,
                isLoading: true,
                errorMessage: null,
                onSelectBasemap: (_) {},
                onToggleVectorTrails: (_) {},
                onRetryLoad: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Ładowanie…'), findsOneWidget);
        expect(find.text('Niedostępne na serwerze'), findsNothing);

        await tester.pumpWidget(
          MaterialApp(
            theme: RidgeTheme.dark(),
            home: Scaffold(
              body: LayerSelectorSheet(
                groupedBasemaps: const {},
                activeBasemapId: null,
                showVectorTrails: true,
                trailsAvailable: false,
                isLoading: false,
                errorMessage: null,
                onSelectBasemap: (_) {},
                onToggleVectorTrails: (_) {},
                onRetryLoad: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Niedostępne na serwerze'), findsOneWidget);
        expect(find.text('Ładowanie…'), findsNothing);
      },
    );

    testWidgets(
      'MapScreen wires search pill, 56dp controls, layers sheet, and place fly-to',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        MapCanvasProps? capturedProps;
        final location = _FakeLocationAdapter(
          currentFix: const LocationFix(latitude: 49.25, longitude: 19.95),
        );
        addTearDown(location.dispose);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 10));
          await db.close();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authControllerProvider.overrideWith(_FakeAuthController.new),
              tilesApiProvider.overrideWithValue(_FakeTilesApi(_testMapConfig)),
              placesApiProvider.overrideWithValue(
                _FakePlacesApi(recent: const [_rysy], results: const [_rysy]),
              ),
              locationAdapterProvider.overrideWithValue(location),
              mapCanvasBuilderProvider.overrideWithValue((context, props) {
                capturedProps = props;
                return const SizedBox.expand(key: ValueKey('stub-map-canvas'));
              }),
            ],
            child: MaterialApp(
              theme: RidgeTheme.dark(),
              home: const MapScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('stub-map-canvas')), findsOneWidget);
        expect(find.text('Szukaj szczytu, schroniska...'), findsOneWidget);
        expect(capturedProps?.styleJson, contains('ridge-trails-vector-layer'));

        // Open search sheet and tap recent peak Rysy
        await tester.tap(find.text('Szukaj szczytu, schroniska...'));
        await tester.pumpAndSettle();
        expect(find.text('Rysy'), findsOneWidget);
        expect(find.text('2499 m n.p.m.'), findsOneWidget);

        await tester.tap(find.text('Rysy'));
        await tester.pumpAndSettle();

        expect(capturedProps?.selectedPlace, _rysy);
        expect(capturedProps?.flyToRequest?.lon, _rysy.lon);
        expect(find.text('Rysy'), findsOneWidget);

        // Open layers sheet and toggle off vector trails
        await tester.tap(find.byTooltip('Warstwy mapy'));
        await tester.pumpAndSettle();
        expect(find.text('Warstwy mapy'), findsOneWidget);

        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(
          capturedProps?.styleJson.contains('ridge-trails-vector-layer'),
          isFalse,
        );
      },
    );
  });
}
