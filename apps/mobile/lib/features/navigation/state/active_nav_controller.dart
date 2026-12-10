import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/platform/haptics_adapter.dart';
import '../../../shared/platform/location_adapter.dart';
import '../../../shared/platform/wakelock_adapter.dart';
import '../../map/model/map_models.dart';
import '../../map/state/map_controller.dart';
import '../../routes/model/route_detail_models.dart';
import '../model/navigation_models.dart';
import 'nav_progress_calculator.dart';
import 'off_route_detector.dart';
import 'pace_estimator.dart';
import 'polyline_tracker.dart';

const String _wakeLockPrefKey = 'ridge_nav_wakelock_enabled';
const String _offRouteThresholdPrefKey = 'ridge_nav_off_route_threshold_m';

final activeNavControllerProvider =
    NotifierProvider<ActiveNavController, ActiveNavState>(
      ActiveNavController.new,
    );

/// Orchestrates active follow-route mountain navigation: live progress projection,
/// remaining elevation & Naismith+pace ETA, next POI telemetry, live split-scrubbing,
/// off-route alerts with haptics, and optional screen wake lock.
class ActiveNavController extends Notifier<ActiveNavState> {
  final PolylineTracker _tracker = const PolylineTracker();
  final OffRouteDetector _offRouteDetector = OffRouteDetector();
  final RollingPaceEstimator _paceEstimator = RollingPaceEstimator();
  bool _prefsHydrated = false;
  DateTime Function() _clock = DateTime.now;

  @override
  ActiveNavState build() {
    final wakelock = ref.read(wakelockAdapterProvider);
    ref.listen<LocationFix?>(mapControllerProvider.select((s) => s.latestFix), (
      _,
      nextFix,
    ) {
      if (nextFix != null && state.isActive) {
        onLocationFix(nextFix);
      }
    });

    ref.onDispose(() {
      unawaited(wakelock.setEnabled(false));
    });

    if (!_prefsHydrated) {
      _prefsHydrated = true;
      unawaited(Future.microtask(_hydratePreferences));
    }

    return const ActiveNavState();
  }

  /// Overrides wall-clock time source for deterministic unit tests.
  void setClockForTesting(DateTime Function() clock) {
    _clock = clock;
  }

  Future<void> _hydratePreferences() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      if (!ref.mounted) return;
      final savedWake = prefs.getBool(_wakeLockPrefKey);
      final savedThreshold = prefs.getDouble(_offRouteThresholdPrefKey);
      if (savedThreshold != null) {
        _offRouteDetector.setThreshold(savedThreshold);
      }
      state = state.copyWith(
        isWakeLockEnabled: savedWake ?? state.isWakeLockEnabled,
        offRouteThresholdM: _offRouteDetector.thresholdMeters,
        offRoute: _offRouteDetector.current,
      );
    } catch (_) {}
  }

  /// Launches active follow-route navigation for [route] and activates GPS tracking on `Mapa`.
  Future<void> startNavigation(
    SavedRoute route, {
    List<RouteProfilePlace> places = const <RouteProfilePlace>[],
  }) async {
    if (!route.hasGeometry) return;

    final cumDist = buildCumulativeDistancesM(route.routeCoords);
    final sortedPlaces = List<RouteProfilePlace>.of(places)
      ..sort((a, b) => a.routeDistanceM.compareTo(b.routeDistanceM));

    _offRouteDetector.reset();
    _paceEstimator.reset();

    final initialProgress = NavProgressCalculator.buildProgress(
      route: route,
      places: sortedPlaces,
      cumDist: cumDist,
      distanceDoneM: 0,
      nearestCoord: route.routeCoords.first,
      crossTrackM: 0,
      hasGpsFix: false,
      offRouteThresholdM: _offRouteDetector.thresholdMeters,
      paceEstimator: _paceEstimator,
      now: _clock(),
      currentElevationM: route.elevationProfile?.firstOrNull?.elevationM,
    );

    state = state.copyWith(
      route: route,
      places: sortedPlaces,
      cumulativeDistancesM: cumDist,
      progress: initialProgress,
      offRoute: _offRouteDetector.current,
      scrubPreview: null,
      isSheetExpanded: false,
    );

    final mapNotifier = ref.read(mapControllerProvider.notifier);
    mapNotifier.showRouteOverlay(
      MapRouteOverlay(
        routeId: route.id,
        name: route.name,
        distanceKm: route.distanceKm,
        coords: route.routeCoords,
        bounds: route.bounds,
      ),
    );
    if (ref.read(mapControllerProvider).trackingMode ==
        CameraTrackingMode.free) {
      unawaited(mapNotifier.cycleTrackingMode());
    }

    if (state.isWakeLockEnabled) {
      unawaited(ref.read(wakelockAdapterProvider).setEnabled(true));
    }

    final existingFix = ref.read(mapControllerProvider).latestFix;
    if (existingFix != null) {
      onLocationFix(existingFix);
    }
  }

  /// Stops active navigation, clears off-route alerts and scrub state, and releases wake lock.
  void stopNavigation() {
    if (!state.isActive) return;
    _offRouteDetector.reset();
    _paceEstimator.reset();
    unawaited(ref.read(wakelockAdapterProvider).setEnabled(false));
    state = state.copyWith(
      route: null,
      places: const <RouteProfilePlace>[],
      cumulativeDistancesM: const <double>[],
      progress: null,
      offRoute: _offRouteDetector.current,
      scrubPreview: null,
      isSheetExpanded: false,
    );
  }

  /// Processes a live GPS fix against the active route polyline and off-route guard.
  void onLocationFix(LocationFix fix) {
    final route = state.route;
    if (route == null || !route.hasGeometry) return;

    final userCoord = GeoCoord(lon: fix.longitude, lat: fix.latitude);
    final prevProgress = state.progress;
    final lastDist = (prevProgress != null && prevProgress.hasGpsFix)
        ? prevProgress.distanceDoneM
        : null;

    final projection = _tracker.project(
      coords: route.routeCoords,
      cumulativeDistancesM: state.cumulativeDistancesM,
      position: userCoord,
      lastProgressM: lastDist,
      headingDegrees: fix.headingDegrees,
    );
    if (projection == null) return;

    final now = fix.timestamp ?? _clock();
    final doneAscent = NavProgressCalculator.computeDoneAscent(
      route,
      state.totalCoordsDistanceM,
      projection.distanceAlongM,
    );
    _paceEstimator.recordSample(
      timestamp: now,
      distanceDoneM: projection.distanceAlongM,
      ascentDoneM: doneAscent,
    );

    final evaluation = _offRouteDetector.evaluate(
      userCoord: userCoord,
      nearestRouteCoord: projection.nearestCoord,
      crossTrackMeters: projection.crossTrackMeters,
      accuracyMeters: fix.accuracyMeters,
      timestamp: now,
    );
    if (evaluation.shouldTriggerAlert) {
      unawaited(ref.read(hapticsAdapterProvider).offRouteAlert());
    }

    final nextProgress = NavProgressCalculator.buildProgress(
      route: route,
      places: state.places,
      cumDist: state.cumulativeDistancesM,
      distanceDoneM: projection.distanceAlongM,
      nearestCoord: projection.nearestCoord,
      crossTrackM: projection.crossTrackMeters,
      hasGpsFix: true,
      offRouteThresholdM: _offRouteDetector.thresholdMeters,
      paceEstimator: _paceEstimator,
      now: now,
      currentElevationM: fix.altitudeMeters,
    );

    final existingScrub = state.scrubPreview;
    state = state.copyWith(
      progress: nextProgress,
      offRoute: evaluation.state,
      userHeadingDegrees: fix.headingDegrees ?? state.userHeadingDegrees,
      scrubPreview: existingScrub != null
          ? NavProgressCalculator.buildScrubPreview(
              route: route,
              places: state.places,
              cumDist: state.cumulativeDistancesM,
              progress: nextProgress,
              targetProfileDistM: existingScrub.targetDistanceM,
              paceEstimator: _paceEstimator,
              now: now,
            )
          : null,
    );
  }

  /// Updates live split-scrubbing preview at [profileDistanceM], or clears it on release (`null`).
  void setScrubDistance(double? profileDistanceM) {
    final route = state.route;
    final progress = state.progress;
    if (route == null || progress == null || profileDistanceM == null) {
      if (state.scrubPreview != null) {
        state = state.copyWith(scrubPreview: null);
      }
      return;
    }

    final preview = NavProgressCalculator.buildScrubPreview(
      route: route,
      places: state.places,
      cumDist: state.cumulativeDistancesM,
      progress: progress,
      targetProfileDistM: profileDistanceM,
      paceEstimator: _paceEstimator,
      now: _clock(),
    );
    state = state.copyWith(scrubPreview: preview);
  }

  void setSheetExpanded(bool expanded) {
    if (state.isSheetExpanded == expanded) return;
    state = state.copyWith(
      isSheetExpanded: expanded,
      scrubPreview: expanded ? state.scrubPreview : null,
    );
  }

  void toggleSheetExpanded() => setSheetExpanded(!state.isSheetExpanded);

  Future<void> toggleWakeLock() async {
    final next = !state.isWakeLockEnabled;
    state = state.copyWith(isWakeLockEnabled: next);
    if (state.isActive) {
      await ref.read(wakelockAdapterProvider).setEnabled(next);
    }
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setBool(_wakeLockPrefKey, next);
    } catch (_) {}
  }

  void toggleOffRouteMute() {
    final nextMuted = !state.offRoute.isAlertMuted;
    _offRouteDetector.setMuted(nextMuted);
    state = state.copyWith(offRoute: _offRouteDetector.current);
  }

  Future<void> setOffRouteThreshold(double meters) async {
    _offRouteDetector.setThreshold(meters);
    state = state.copyWith(
      offRouteThresholdM: _offRouteDetector.thresholdMeters,
      offRoute: _offRouteDetector.current,
    );
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setDouble(
        _offRouteThresholdPrefKey,
        _offRouteDetector.thresholdMeters,
      );
    } catch (_) {}
  }
}
