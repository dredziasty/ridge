import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/app/theme_mode_provider.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/map/state/map_controller.dart';
import 'package:ridge_mobile/features/navigation/state/active_nav_controller.dart';
import 'package:ridge_mobile/features/routes/model/route_detail_models.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/platform/haptics_adapter.dart';
import 'package:ridge_mobile/shared/platform/location_adapter.dart';
import 'package:ridge_mobile/shared/platform/wakelock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWakelockAdapter implements WakelockAdapter {
  final List<bool> calls = <bool>[];

  @override
  Future<void> setEnabled(bool enabled) async {
    calls.add(enabled);
  }
}

class _FakeHapticsAdapter implements HapticsAdapter {
  int offRouteAlerts = 0;

  @override
  Future<void> offRouteAlert() async {
    offRouteAlerts++;
  }

  @override
  Future<void> selectionClick() async {}
}

class _FakeMapController extends MapViewController {
  @override
  MapViewState build() => const MapViewState();

  @override
  Future<void> cycleTrackingMode() async {
    state = state.copyWith(trackingMode: CameraTrackingMode.followGps);
  }
}

SavedRoute _sampleRoute() {
  const coords = <GeoCoord>[
    GeoCoord(lon: 20.000, lat: 49.250),
    GeoCoord(lon: 20.015, lat: 49.250),
    GeoCoord(lon: 20.030, lat: 49.250),
  ];
  final cum = buildCumulativeDistancesM(coords);
  final total = cum.last;
  return SavedRoute(
    summary: RouteSummary(
      id: 'nav-1',
      name: 'Hala Gąsienicowa',
      distanceKm: total / 1000.0,
      ascentM: 500,
      createdAt: '2026-08-15T08:00:00Z',
    ),
    routeCoords: coords,
    elevationProfile: <ElevationSample>[
      const ElevationSample(distanceM: 0, elevationM: 1000),
      ElevationSample(distanceM: cum[1], elevationM: 1300),
      ElevationSample(distanceM: total, elevationM: 1500),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'startNavigation, split-scrubbing, off-route haptics, and wake lock',
    () async {
      final wakelock = _FakeWakelockAdapter();
      final haptics = _FakeHapticsAdapter();
      final now = DateTime.utc(2026, 8, 15, 10, 0, 0);

      final container = ProviderContainer(
        overrides: [
          mapControllerProvider.overrideWith(_FakeMapController.new),
          wakelockAdapterProvider.overrideWithValue(wakelock),
          hapticsAdapterProvider.overrideWithValue(haptics),
          sharedPreferencesProvider.overrideWith(
            (_) => SharedPreferences.getInstance(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(activeNavControllerProvider.notifier);
      controller.setClockForTesting(() => now);
      final route = _sampleRoute();
      final cum = buildCumulativeDistancesM(route.routeCoords);

      await controller.startNavigation(
        route,
        places: <RouteProfilePlace>[
          RouteProfilePlace(
            id: 'poi-1',
            name: 'Murowaniec',
            kind: 'hut',
            elevationM: 1500,
            lon: 20.030,
            lat: 49.250,
            routeDistanceM: cum.last,
          ),
        ],
      );

      final started = container.read(activeNavControllerProvider);
      expect(started.isActive, isTrue);
      expect(started.progress?.remainingAscentM, closeTo(500.0, 1.0));
      expect(started.progress?.nextPoi?.place.name, 'Murowaniec');
      expect(
        container.read(mapControllerProvider).activeRouteOverlay?.routeId,
        'nav-1',
      );

      // Feed live GPS fix at midpoint (~1.09 km, 1300 m).
      controller.onLocationFix(
        LocationFix(
          latitude: 49.250,
          longitude: 20.015,
          accuracyMeters: 6.0,
          altitudeMeters: 1300.0,
          timestamp: now,
        ),
      );
      final mid = container.read(activeNavControllerProvider);
      expect(mid.progress!.hasGpsFix, isTrue);
      expect(mid.progress!.distanceDoneM, closeTo(cum[1], 5.0));
      expect(mid.progress!.remainingAscentM, closeTo(200.0, 2.0));

      // Split-scrubbing ahead to summit/hut at cum.last computes delta from live GPS!
      controller.setScrubDistance(cum.last);
      final scrubbed = container.read(activeNavControllerProvider);
      expect(scrubbed.scrubPreview, isNotNull);
      expect(
        scrubbed.scrubPreview!.deltaDistanceM,
        closeTo(cum.last - cum[1], 10.0),
      );
      expect(scrubbed.scrubPreview!.deltaAscentM, closeTo(200.0, 2.0));
      expect(scrubbed.scrubPreview!.snappedPoi?.name, 'Murowaniec');

      // Releasing scrub snaps back to live progress.
      controller.setScrubDistance(null);
      expect(container.read(activeNavControllerProvider).scrubPreview, isNull);

      // Off-route deviation (~80 m north) confirmed after 8 s fires haptics once.
      controller.onLocationFix(
        LocationFix(
          latitude: 49.25072,
          longitude: 20.015,
          accuracyMeters: 6.0,
          timestamp: now.add(const Duration(seconds: 2)),
        ),
      );
      expect(haptics.offRouteAlerts, 0);
      controller.onLocationFix(
        LocationFix(
          latitude: 49.25072,
          longitude: 20.015,
          accuracyMeters: 6.0,
          timestamp: now.add(const Duration(seconds: 11)),
        ),
      );
      expect(
        container.read(activeNavControllerProvider).offRoute.isOffRoute,
        isTrue,
      );
      expect(haptics.offRouteAlerts, 1);

      // Wake lock toggles on and releases automatically on stopNavigation.
      await controller.toggleWakeLock();
      expect(wakelock.calls.last, isTrue);
      controller.stopNavigation();
      expect(container.read(activeNavControllerProvider).isActive, isFalse);
      expect(wakelock.calls.last, isFalse);
    },
  );
}
