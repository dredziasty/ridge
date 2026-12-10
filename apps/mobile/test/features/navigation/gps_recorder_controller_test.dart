import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/app/theme_mode_provider.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/state/map_controller.dart';
import 'package:ridge_mobile/features/navigation/model/recording_models.dart';
import 'package:ridge_mobile/features/navigation/state/active_nav_controller.dart';
import 'package:ridge_mobile/features/navigation/state/gps_recorder_controller.dart';
import 'package:ridge_mobile/features/routes/api/routes_api.dart';
import 'package:ridge_mobile/features/routes/model/route_detail_models.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/features/routes/state/routes_list_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/db/daos/recordings_dao.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/platform/gpx_file_adapter.dart';
import 'package:ridge_mobile/shared/platform/haptics_adapter.dart';
import 'package:ridge_mobile/shared/platform/recorder_service.dart';
import 'package:ridge_mobile/shared/platform/wakelock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    connectionMode: ConnectionMode.online,
  );
}

class _FakeRoutesListController extends RoutesListController {
  final List<RouteSummary> upserted = <RouteSummary>[];

  @override
  RoutesListState build() => const RoutesListState(isInitialLoading: false);

  @override
  void upsertRouteInList(RouteSummary updated) {
    upserted.add(updated);
    super.upsertRouteInList(updated);
  }
}

class _FakeMapController extends MapViewController {
  @override
  MapViewState build() => const MapViewState();

  @override
  Future<void> cycleTrackingMode() async {}
}

class _NoopWakelock implements WakelockAdapter {
  @override
  Future<void> setEnabled(bool enabled) async {}
}

class _NoopHaptics implements HapticsAdapter {
  @override
  Future<void> offRouteAlert() async {}

  @override
  Future<void> selectionClick() async {}
}

class _FakeGpxAdapter implements GpxFileAdapter {
  String? lastExportedName;
  String? lastExportedXml;

  @override
  Future<IncomingGpxFile?> consumeInitialIntent() async => null;

  @override
  Future<void> exportAndShareGpx({
    required String fileName,
    required String gpxXml,
  }) async {
    lastExportedName = fileName;
    lastExportedXml = gpxXml;
  }

  @override
  Future<IncomingGpxFile?> pickGpxFile() async => null;

  @override
  Stream<IncomingGpxFile> watchIncomingIntents() => const Stream.empty();
}

class _FakeRecorderService implements RecorderService {
  final StreamController<RecorderServiceEvent> controller =
      StreamController<RecorderServiceEvent>.broadcast();
  bool running = false;
  String? lastSessionId;
  int pauseCalls = 0;
  int resumeCalls = 0;

  @override
  Stream<RecorderServiceEvent> get events => controller.stream;

  @override
  Future<bool> isRunning() async => running;

  @override
  Future<RecorderPermissionsSnapshot> checkPermissions() async =>
      const RecorderPermissionsSnapshot(
        foregroundLocation: true,
        backgroundLocation: true,
        notifications: true,
        ignoringBatteryOptimizations: true,
      );

  @override
  Future<bool> requestBackgroundLocation() async => true;

  @override
  Future<bool> requestForegroundLocation() async => true;

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async => true;

  @override
  Future<bool> requestNotifications() async => true;

  @override
  Future<void> openBatteryOptimizationSettings() async {}

  @override
  Future<void> start({
    required String sessionId,
    required RecordingPreset preset,
    required double initialDistanceM,
    required double initialAscentM,
    required int initialElapsedSec,
    required int initialSeq,
    bool startPaused = false,
  }) async {
    running = true;
    lastSessionId = sessionId;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<void> stop() async {
    running = false;
  }
}

class _FakeRoutesApi extends RoutesApi {
  _FakeRoutesApi()
    : super(RidgeApiClient(readBaseUrl: () => null, readToken: () => null));

  bool failNetwork = false;
  final List<Map<String, dynamic>> createdPayloads = <Map<String, dynamic>>[];
  final List<(String, bool)> statsExclusions = <(String, bool)>[];

  @override
  Future<RouteSummary> createRouteFromRawPayload(
    Map<String, dynamic> payload,
  ) async {
    if (failNetwork) {
      throw const NetworkApiError(message: 'offline');
    }
    createdPayloads.add(Map<String, dynamic>.from(payload));
    return RouteSummary(
      id: 'srv-${createdPayloads.length}',
      name: payload['name'] as String,
      distanceKm: (payload['distance_km'] as num).toDouble(),
      createdAt: '2026-08-15T12:00:00Z',
    );
  }

  @override
  Future<RouteSummary> setRouteStatsExclusion(
    String routeId, {
    required bool excludeFromStats,
  }) async {
    statsExclusions.add((routeId, excludeFromStats));
    return RouteSummary(
      id: routeId,
      name: 'Recorded',
      distanceKm: 1.0,
      createdAt: '2026-08-15T12:00:00Z',
      excludeFromStats: excludeFromStats,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('GpsTrackFilter', () {
    test(
      'rejects accuracy > 35 m, stationary jitter, and speed spikes; allows resume gap',
      () {
        final filter = GpsTrackFilter();
        const preset = RecordingPreset.balanced;

        // Reject high accuracy error (> 35 m).
        expect(
          filter
              .evaluate(
                lat: 49.250,
                lon: 20.000,
                ele: 1000,
                accuracyM: 42.0,
                timestampSec: 1000,
                preset: preset,
                previousPoint: null,
              )
              .accepted,
          isFalse,
        );

        // Accept first valid point.
        expect(
          filter
              .evaluate(
                lat: 49.250,
                lon: 20.000,
                ele: 1000,
                accuracyM: 8.0,
                timestampSec: 1000,
                preset: preset,
                previousPoint: null,
              )
              .accepted,
          isTrue,
        );
        const p0 = RecordedTrackPoint(
          seq: 0,
          lat: 49.250,
          lon: 20.000,
          ele: 1000,
          accuracyM: 8.0,
          timestampSec: 1000,
        );

        // Reject stationary jitter (< 3 m).
        expect(
          filter
              .evaluate(
                lat: 49.25001,
                lon: 20.00001,
                ele: 1001,
                accuracyM: 8.0,
                timestampSec: 1010,
                preset: preset,
                previousPoint: p0,
              )
              .accepted,
          isFalse,
        );

        // Reject teleport spike (> 15 m/s: ~555 m in 5 s = 111 m/s).
        expect(
          filter
              .evaluate(
                lat: 49.255,
                lon: 20.000,
                ele: 1010,
                accuracyM: 8.0,
                timestampSec: 1005,
                preset: preset,
                previousPoint: p0,
              )
              .accepted,
          isFalse,
        );

        // Accept realistic hiking movement (~22 m in 10 s, +10 m climb).
        final moved = filter.evaluate(
          lat: 49.2502,
          lon: 20.000,
          ele: 1010,
          accuracyM: 6.0,
          timestampSec: 1010,
          preset: preset,
          previousPoint: p0,
        );
        expect(moved.accepted, isTrue);
        expect(moved.deltaDistanceM, closeTo(22.2, 2.0));
        expect(moved.deltaAscentM, closeTo(10.0, 0.1));

        // After pause/resume gap, large jump is accepted without adding jump distance.
        final resumed = filter.evaluate(
          lat: 49.260,
          lon: 20.010,
          ele: 1200,
          accuracyM: 7.0,
          timestampSec: 1300,
          preset: preset,
          previousPoint: p0,
          isResumeGap: true,
        );
        expect(resumed.accepted, isTrue);
        expect(resumed.deltaDistanceM, 0.0);
        expect(resumed.deltaAscentM, 0.0);
      },
    );
  });

  group(
    'GpsRecorderController — crash recovery, offline upload queue, concurrent nav',
    () {
      test(
        'detects unfinished session in Drift SQLite on startup and finalizes/uploads payload',
        () async {
          final db = AppDatabase.forTesting(NativeDatabase.memory());
          addTearDown(db.close);
          final dao = RecordingsDao(db);

          // Seed an unfinished session left over from a killed UI process.
          await dao.createSession(
            id: 'rec_crashed_1',
            preset: 'balanced',
            startedAt: DateTime.utc(2026, 8, 15, 9, 0),
          );
          await dao.appendPoint(
            sessionId: 'rec_crashed_1',
            seq: 0,
            lat: 49.250,
            lon: 20.000,
            ele: 1000,
            accuracyM: 5,
            timestampSec: 1755248400,
            elapsedSec: 0,
            distanceM: 0,
            ascentM: 0,
          );
          await dao.appendPoint(
            sessionId: 'rec_crashed_1',
            seq: 1,
            lat: 49.255,
            lon: 20.005,
            ele: 1120,
            accuracyM: 6,
            timestampSec: 1755249000,
            elapsedSec: 600,
            distanceM: 660,
            ascentM: 120,
          );

          final fakeService = _FakeRecorderService();
          final fakeApi = _FakeRoutesApi()..failNetwork = true;
          final fakeGpx = _FakeGpxAdapter();

          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authControllerProvider.overrideWith(_FakeAuthController.new),
              routesListControllerProvider.overrideWith(
                _FakeRoutesListController.new,
              ),
              routesApiProvider.overrideWithValue(fakeApi),
              recorderServiceProvider.overrideWithValue(fakeService),
              gpxFileAdapterProvider.overrideWithValue(fakeGpx),
              sharedPreferencesProvider.overrideWith(
                (_) => SharedPreferences.getInstance(),
              ),
            ],
          );
          addTearDown(() async {
            await fakeService.controller.close();
            container.dispose();
          });

          // Trigger provider initialization & wait for microtask crash-recovery check.
          container.read(gpsRecorderControllerProvider);
          await Future<void>.delayed(const Duration(milliseconds: 80));

          final state = container.read(gpsRecorderControllerProvider);
          expect(state.recoveredSession, isNotNull);
          expect(state.recoveredSession!.sessionId, 'rec_crashed_1');
          expect(state.recoveredSession!.pointCount, 2);

          final recNotifier = container.read(
            gpsRecorderControllerProvider.notifier,
          );
          final draft = await recNotifier.finalizeRecoveredSession();
          expect(draft, isNotNull);
          expect(draft!.points.length, 2);

          // Save while offline -> queued in SQLite pending_route_uploads.
          final offlineOutcome = await recNotifier.saveDraft(
            draft: draft,
            name: 'Szlak z awarii',
            tags: const ['Tatry'],
            tripDate: '2026-08-15',
            excludeFromStats: true,
          );
          expect(offlineOutcome.uploadedImmediately, isFalse);
          final queued = await dao.listPendingUploads();
          expect(queued.length, 1);

          // Reconnect online and flush pending uploads -> verifies POST /routes payload contract!
          fakeApi.failNetwork = false;
          final flushedCount = await recNotifier.flushPendingUploads();
          expect(flushedCount, 1);
          expect(fakeApi.createdPayloads.length, 1);
          final sent = fakeApi.createdPayloads.first;
          expect(sent['source'], 'gpx');
          expect(sent['elevation_profile'], isNull);
          expect((sent['route_coords'] as List).length, 2);
          expect(sent['track_timestamps'], [1755248400, 1755249000]);
          expect(fakeApi.statsExclusions, [('srv-1', true)]);
          expect(await dao.listPendingUploads(), isEmpty);
          expect(await dao.getSessionById('rec_crashed_1'), isNull);
        },
      );

      test(
        'operates concurrently with ActiveNavController without interference',
        () async {
          final db = AppDatabase.forTesting(NativeDatabase.memory());
          addTearDown(db.close);
          final fakeService = _FakeRecorderService();

          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authControllerProvider.overrideWith(_FakeAuthController.new),
              routesListControllerProvider.overrideWith(
                _FakeRoutesListController.new,
              ),
              mapControllerProvider.overrideWith(_FakeMapController.new),
              routesApiProvider.overrideWithValue(_FakeRoutesApi()),
              recorderServiceProvider.overrideWithValue(fakeService),
              gpxFileAdapterProvider.overrideWithValue(_FakeGpxAdapter()),
              wakelockAdapterProvider.overrideWithValue(_NoopWakelock()),
              hapticsAdapterProvider.overrideWithValue(_NoopHaptics()),
              sharedPreferencesProvider.overrideWith(
                (_) => SharedPreferences.getInstance(),
              ),
            ],
          );
          addTearDown(() async {
            await fakeService.controller.close();
            container.dispose();
          });

          const planned = SavedRoute(
            summary: RouteSummary(
              id: 'plan-1',
              name: 'Babia Góra',
              distanceKm: 2.0,
              createdAt: '2026-08-10T08:00:00Z',
            ),
            routeCoords: [
              GeoCoord(lon: 19.520, lat: 49.570),
              GeoCoord(lon: 19.530, lat: 49.573),
            ],
          );

          await container
              .read(activeNavControllerProvider.notifier)
              .startNavigation(planned);
          await container
              .read(gpsRecorderControllerProvider.notifier)
              .startRecording();

          final sid = container.read(gpsRecorderControllerProvider).sessionId!;
          fakeService.controller.add(
            RecorderPointEvent(
              sessionId: sid,
              point: const RecordedTrackPoint(
                seq: 0,
                lat: 49.570,
                lon: 19.520,
                ele: 1100,
                timestampSec: 1755250000,
              ),
              distanceM: 0,
              ascentM: 0,
              elapsedSec: 5,
              persistedByService: false,
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 40));

          expect(container.read(activeNavControllerProvider).isActive, isTrue);
          expect(
            container.read(gpsRecorderControllerProvider).isRecording,
            isTrue,
          );
          expect(
            container.read(gpsRecorderControllerProvider).points.length,
            1,
          );

          // Stopping navigation leaves recording active!
          container.read(activeNavControllerProvider.notifier).stopNavigation();
          expect(container.read(activeNavControllerProvider).isActive, isFalse);
          expect(
            container.read(gpsRecorderControllerProvider).isRecording,
            isTrue,
          );
        },
      );
    },
  );
}
