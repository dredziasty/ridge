import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';
import '../../map/model/map_models.dart';
import '../../routes/model/route_detail_models.dart';

const Object _navSentinel = Object();

/// Default and allowed bounds for configurable off-route deviation threshold.
const double defaultOffRouteThresholdM = 45.0;
const double minOffRouteThresholdM = 25.0;
const double maxOffRouteThresholdM = 100.0;

/// Upcoming landmark along the active route ahead of the hiker's current GPS position.
@immutable
class NextPoiProgress {
  const NextPoiProgress({
    required this.place,
    required this.distanceAheadM,
    required this.ascentAheadM,
    required this.estimatedMinutesAhead,
  });

  final RouteProfilePlace place;
  final double distanceAheadM;
  final double ascentAheadM;
  final int estimatedMinutesAhead;
}

/// Live progress snapshot computed from the latest GPS fix along the active route.
@immutable
class NavProgress {
  const NavProgress({
    required this.distanceDoneM,
    required this.distanceRemainingM,
    required this.totalDistanceM,
    required this.remainingAscentM,
    required this.remainingDescentM,
    required this.estimatedRemainingMinutes,
    required this.eta,
    required this.nearestCoord,
    required this.crossTrackMeters,
    required this.hasGpsFix,
    this.currentElevationM,
    this.nextPoi,
    this.isArrived = false,
  });

  final double distanceDoneM;
  final double distanceRemainingM;
  final double totalDistanceM;
  final double remainingAscentM;
  final double remainingDescentM;
  final int estimatedRemainingMinutes;
  final DateTime eta;
  final GeoCoord nearestCoord;
  final double crossTrackMeters;
  final bool hasGpsFix;
  final double? currentElevationM;
  final NextPoiProgress? nextPoi;
  final bool isArrived;

  double get progressFraction => totalDistanceM > 0
      ? (distanceDoneM / totalDistanceM).clamp(0.0, 1.0)
      : 0.0;
}

/// Current off-route guard status with return bearing and distance back to trail.
@immutable
class OffRouteState {
  const OffRouteState({
    this.isOffRoute = false,
    this.isPendingConfirmation = false,
    this.distanceMeters = 0,
    this.returnBearingDegrees = 0,
    this.nearestRouteCoord,
    this.thresholdMeters = defaultOffRouteThresholdM,
    this.isAlertMuted = false,
  });

  final bool isOffRoute;
  final bool isPendingConfirmation;
  final double distanceMeters;
  final double returnBearingDegrees;
  final GeoCoord? nearestRouteCoord;
  final double thresholdMeters;
  final bool isAlertMuted;

  OffRouteState copyWith({
    bool? isOffRoute,
    bool? isPendingConfirmation,
    double? distanceMeters,
    double? returnBearingDegrees,
    Object? nearestRouteCoord = _navSentinel,
    double? thresholdMeters,
    bool? isAlertMuted,
  }) {
    return OffRouteState(
      isOffRoute: isOffRoute ?? this.isOffRoute,
      isPendingConfirmation:
          isPendingConfirmation ?? this.isPendingConfirmation,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      returnBearingDegrees: returnBearingDegrees ?? this.returnBearingDegrees,
      nearestRouteCoord: identical(nearestRouteCoord, _navSentinel)
          ? this.nearestRouteCoord
          : nearestRouteCoord as GeoCoord?,
      thresholdMeters: thresholdMeters ?? this.thresholdMeters,
      isAlertMuted: isAlertMuted ?? this.isAlertMuted,
    );
  }
}

/// Live split-scrubbing preview relative to the user's current GPS position along the route.
@immutable
class ScrubPreview {
  const ScrubPreview({
    required this.targetDistanceM,
    required this.targetCoord,
    required this.targetElevationM,
    required this.gradePct,
    required this.deltaDistanceM,
    required this.deltaAscentM,
    required this.deltaDescentM,
    required this.estimatedMinutes,
    required this.eta,
    this.snappedPoi,
  });

  final double targetDistanceM;
  final GeoCoord targetCoord;
  final double targetElevationM;
  final double gradePct;

  /// Signed distance from current GPS progress (`>= 0` ahead, `< 0` behind).
  final double deltaDistanceM;
  final double deltaAscentM;
  final double deltaDescentM;
  final int estimatedMinutes;
  final DateTime eta;
  final RouteProfilePlace? snappedPoi;

  bool get isAhead => deltaDistanceM >= 0;
}

/// Complete state owned by `ActiveNavController`.
@immutable
class ActiveNavState {
  const ActiveNavState({
    this.route,
    this.places = const <RouteProfilePlace>[],
    this.cumulativeDistancesM = const <double>[],
    this.progress,
    this.offRoute = const OffRouteState(),
    this.scrubPreview,
    this.isSheetExpanded = false,
    this.isWakeLockEnabled = false,
    this.userHeadingDegrees,
    this.offRouteThresholdM = defaultOffRouteThresholdM,
  });

  final SavedRoute? route;
  final List<RouteProfilePlace> places;
  final List<double> cumulativeDistancesM;
  final NavProgress? progress;
  final OffRouteState offRoute;
  final ScrubPreview? scrubPreview;
  final bool isSheetExpanded;
  final bool isWakeLockEnabled;
  final double? userHeadingDegrees;
  final double offRouteThresholdM;

  bool get isActive => route != null;

  double get totalCoordsDistanceM =>
      cumulativeDistancesM.isNotEmpty ? cumulativeDistancesM.last : 0.0;

  ActiveNavState copyWith({
    Object? route = _navSentinel,
    List<RouteProfilePlace>? places,
    List<double>? cumulativeDistancesM,
    Object? progress = _navSentinel,
    OffRouteState? offRoute,
    Object? scrubPreview = _navSentinel,
    bool? isSheetExpanded,
    bool? isWakeLockEnabled,
    Object? userHeadingDegrees = _navSentinel,
    double? offRouteThresholdM,
  }) {
    return ActiveNavState(
      route: identical(route, _navSentinel) ? this.route : route as SavedRoute?,
      places: places ?? this.places,
      cumulativeDistancesM: cumulativeDistancesM ?? this.cumulativeDistancesM,
      progress: identical(progress, _navSentinel)
          ? this.progress
          : progress as NavProgress?,
      offRoute: offRoute ?? this.offRoute,
      scrubPreview: identical(scrubPreview, _navSentinel)
          ? this.scrubPreview
          : scrubPreview as ScrubPreview?,
      isSheetExpanded: isSheetExpanded ?? this.isSheetExpanded,
      isWakeLockEnabled: isWakeLockEnabled ?? this.isWakeLockEnabled,
      userHeadingDegrees: identical(userHeadingDegrees, _navSentinel)
          ? this.userHeadingDegrees
          : userHeadingDegrees as double?,
      offRouteThresholdM: offRouteThresholdM ?? this.offRouteThresholdM,
    );
  }
}

/// Formats remaining clock ETA as `HH:mm` using tabular-friendly 24h zero-padded digits.
String formatClockHm(DateTime dt) {
  final local = dt.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
