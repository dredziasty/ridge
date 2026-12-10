import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/map/state/route_colors_controller.dart';
import 'package:ridge_mobile/features/navigation/model/navigation_models.dart';
import 'package:ridge_mobile/features/navigation/model/recording_models.dart';
import 'package:ridge_mobile/features/navigation/state/active_nav_controller.dart';
import 'package:ridge_mobile/features/navigation/state/gps_recorder_controller.dart';
import 'package:ridge_mobile/features/profile/screens/recording_settings_screen.dart';
import 'package:ridge_mobile/features/profile/state/sync_queue_controller.dart';
import 'package:ridge_mobile/shared/platform/recorder_service.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _SpyRecorderController extends GpsRecorderController {
  _SpyRecorderController([this._initial = const RecordingState()]);

  final RecordingState _initial;
  RecordingPreset? selectedPreset;

  @override
  RecordingState build() => _initial;

  @override
  Future<void> setPreset(RecordingPreset preset) async {
    selectedPreset = preset;
    state = state.copyWith(preset: preset);
  }
}

class _SpyActiveNavController extends ActiveNavController {
  double? updatedThreshold;
  int wakeLockToggles = 0;

  @override
  ActiveNavState build() => const ActiveNavState();

  @override
  Future<void> setOffRouteThreshold(double meters) async {
    updatedThreshold = meters;
    state = state.copyWith(offRouteThresholdM: meters);
  }

  @override
  Future<void> toggleWakeLock() async {
    wakeLockToggles++;
    state = state.copyWith(isWakeLockEnabled: !state.isWakeLockEnabled);
  }
}

class _SpySyncQueueController extends SyncQueueController {
  bool? updatedWifiOnly;

  @override
  SyncQueueState build() => const SyncQueueState();

  @override
  Future<void> setWifiOnlyPhotos(bool value) async {
    updatedWifiOnly = value;
    state = state.copyWith(wifiOnlyPhotos: value);
  }
}

class _SpyRouteColorsController extends RouteColorsController {
  String? updatedPlanning;
  String? updatedDisplay;

  @override
  RouteColorsState build() => const RouteColorsState();

  @override
  Future<void> setPlanningColor(String rawHex) async {
    updatedPlanning = rawHex;
    state = state.copyWith(planningHex: rawHex);
  }

  @override
  Future<void> setDisplayColor(String rawHex) async {
    updatedDisplay = rawHex;
    state = state.copyWith(displayHex: rawHex);
  }
}

class _FakeRecorderService implements RecorderService {
  _FakeRecorderService(this.snapshot);

  RecorderPermissionsSnapshot snapshot;
  int batterySettingsOpens = 0;
  int bgRequests = 0;
  int batteryRequests = 0;

  @override
  Stream<RecorderServiceEvent> get events =>
      const Stream<RecorderServiceEvent>.empty();

  @override
  Future<bool> isRunning() async => false;

  @override
  Future<RecorderPermissionsSnapshot> checkPermissions() async => snapshot;

  @override
  Future<bool> requestForegroundLocation() async => true;

  @override
  Future<bool> requestBackgroundLocation() async {
    bgRequests++;
    snapshot = const RecorderPermissionsSnapshot(
      foregroundLocation: true,
      backgroundLocation: true,
      notifications: true,
      ignoringBatteryOptimizations: false,
    );
    return true;
  }

  @override
  Future<bool> requestNotifications() async => true;

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async {
    batteryRequests++;
    return true;
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    batterySettingsOpens++;
  }

  @override
  Future<void> start({
    required String sessionId,
    required RecordingPreset preset,
    required double initialDistanceM,
    required double initialAscentM,
    required int initialElapsedSec,
    required int initialSeq,
    bool startPaused = false,
  }) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets(
    'RecordingSettingsScreen renders and updates all field controls on Android in dark & light at 1.3x',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        final recSpy = _SpyRecorderController();
        final navSpy = _SpyActiveNavController();
        final syncSpy = _SpySyncQueueController();
        final colorsSpy = _SpyRouteColorsController();
        final service = _FakeRecorderService(
          const RecorderPermissionsSnapshot(
            foregroundLocation: true,
            backgroundLocation: false,
            notifications: true,
            ignoringBatteryOptimizations: false,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(theme.brightness),
            overrides: [
              gpsRecorderControllerProvider.overrideWith(() => recSpy),
              activeNavControllerProvider.overrideWith(() => navSpy),
              syncQueueControllerProvider.overrideWith(() => syncSpy),
              routeColorsControllerProvider.overrideWith(() => colorsSpy),
              recorderServiceProvider.overrideWithValue(service),
            ],
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const RecordingSettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nagrywanie i nawigacja'), findsOneWidget);
        expect(find.text('Próbkowanie GPS'), findsOneWidget);

        await tester.tap(find.text('Oszczędny'));
        await tester.pump();
        expect(recSpy.selectedPreset, RecordingPreset.batterySaver);

        await tester.tap(find.text('60 m'));
        await tester.pump();
        expect(navSpy.updatedThreshold, 60.0);

        await tester.scrollUntilVisible(
          find.text('Nie wygaszaj ekranu'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Nie wygaszaj ekranu'));
        await tester.pump();
        expect(navSpy.wakeLockToggles, 1);

        await tester.scrollUntilVisible(
          find.text('Kolory tras na mapie'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byTooltip('Błękit lodowcowy').first);
        await tester.pump();
        expect(colorsSpy.updatedPlanning, '#0ea5e9');

        await tester.scrollUntilVisible(
          find.text('Wysyłaj zdjęcia tylko przez Wi-Fi'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Wysyłaj zdjęcia tylko przez Wi-Fi'));
        await tester.pump();
        expect(syncSpy.updatedWifiOnly, isTrue);

        await tester.scrollUntilVisible(
          find.text('Otwórz ustawienia baterii'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Lokalizacja w tle'), findsOneWidget);
        expect(find.text('Bez ograniczeń baterii'), findsOneWidget);

        await tester.tap(find.text('Włącz').first);
        await tester.pumpAndSettle();
        expect(service.bgRequests, 1);

        await tester.tap(find.text('Otwórz ustawienia baterii'));
        await tester.pumpAndSettle();
        expect(service.batterySettingsOpens, 1);

        expect(find.text('Wymaga uprawnień'), findsOneWidget);
        expect(find.text('Gotowe do pracy w tle'), findsNothing);
        expect(find.text('Ochrona przed usypianiem GPS'), findsNothing);
        expect(
          find.text(
            'Utrzymuje podświetlenie ekranu podczas aktywnej nawigacji.',
          ),
          findsNothing,
        );
        expect(
          find.text('Synchronizowane między telefonem a przeglądarką.'),
          findsNothing,
        );
        expect(
          find.text('Oszczędza transfer komórkowy w górach.'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('RecordingSettingsScreen adapts battery section cleanly on iOS', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final service = _FakeRecorderService(
      const RecorderPermissionsSnapshot(
        foregroundLocation: true,
        backgroundLocation: true,
        notifications: true,
        ignoringBatteryOptimizations: true,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gpsRecorderControllerProvider.overrideWith(
            _SpyRecorderController.new,
          ),
          activeNavControllerProvider.overrideWith(_SpyActiveNavController.new),
          syncQueueControllerProvider.overrideWith(_SpySyncQueueController.new),
          routeColorsControllerProvider.overrideWith(
            _SpyRouteColorsController.new,
          ),
          recorderServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          theme: RidgeTheme.dark(),
          home: const RecordingSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Bateria i praca w tle'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Gotowe do pracy w tle'), findsNothing);
    expect(find.text('Wymaga uprawnień'), findsNothing);
    expect(find.text('Otwórz ustawienia baterii'), findsNothing);
    expect(find.text('Ochrona przed usypianiem GPS'), findsNothing);
    expect(find.textContaining('Na iOS wybierz'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
