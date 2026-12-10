import 'dart:math' as math;

import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../../map/model/map_models.dart';
import '../../routes/model/route_detail_models.dart';
import '../model/navigation_models.dart';
import 'pace_estimator.dart';

const double navArrivalThresholdM = 35.0;

/// Pure calculation helpers converting polyline progress into telemetry & split-scrub previews.
abstract final class NavProgressCalculator {
  static NavProgress buildProgress({
    required SavedRoute route,
    required List<RouteProfilePlace> places,
    required List<double> cumDist,
    required double distanceDoneM,
    required GeoCoord nearestCoord,
    required double crossTrackM,
    required bool hasGpsFix,
    required double offRouteThresholdM,
    required RollingPaceEstimator paceEstimator,
    required DateTime now,
    double? currentElevationM,
  }) {
    final totalCoordsM = cumDist.isNotEmpty
        ? cumDist.last
        : route.distanceKm * 1000.0;
    final profile = route.elevationProfile;
    final profileTotalM = (profile != null && profile.length >= 2)
        ? profile.last.distanceM
        : totalCoordsM;
    final scale = totalCoordsM > 0 ? profileTotalM / totalCoordsM : 1.0;
    final clampedDoneM = distanceDoneM.clamp(0.0, totalCoordsM);
    final remainingCoordsM = math.max(0.0, totalCoordsM - clampedDoneM);
    final profileDoneM = (clampedDoneM * scale).clamp(0.0, profileTotalM);

    final remSeg = computeSegmentStats(profile, profileDoneM, profileTotalM);
    final remainingAscent = remSeg?.ascentM ?? 0.0;
    final remainingDescent = remSeg?.descentM ?? 0.0;
    final remainingMin = paceEstimator.estimateSegmentMinutes(
      distanceM: remainingCoordsM,
      ascentM: remainingAscent,
      descentM: remainingDescent,
    );
    final isArrived =
        hasGpsFix &&
        remainingCoordsM <= navArrivalThresholdM &&
        crossTrackM <= offRouteThresholdM;

    final nextPoi = _resolveNextPoi(
      places: places,
      profile: profile,
      doneCoordsM: clampedDoneM,
      scale: scale,
      profileDoneM: profileDoneM,
      profileTotalM: profileTotalM,
      paceEstimator: paceEstimator,
    );

    final resolvedElev =
        currentElevationM ??
        (profile != null && profile.isNotEmpty
            ? sampleElevationAtDistance(profile, profileDoneM)
            : null);

    return NavProgress(
      distanceDoneM: clampedDoneM,
      distanceRemainingM: isArrived ? 0.0 : remainingCoordsM,
      totalDistanceM: totalCoordsM,
      remainingAscentM: isArrived ? 0.0 : remainingAscent,
      remainingDescentM: isArrived ? 0.0 : remainingDescent,
      estimatedRemainingMinutes: isArrived ? 0 : remainingMin,
      eta: now.add(Duration(minutes: isArrived ? 0 : remainingMin)),
      nearestCoord: nearestCoord,
      crossTrackMeters: crossTrackM,
      hasGpsFix: hasGpsFix,
      currentElevationM: resolvedElev,
      nextPoi: nextPoi,
      isArrived: isArrived,
    );
  }

  static ScrubPreview? buildScrubPreview({
    required SavedRoute route,
    required List<RouteProfilePlace> places,
    required List<double> cumDist,
    required NavProgress progress,
    required double targetProfileDistM,
    required RollingPaceEstimator paceEstimator,
    required DateTime now,
  }) {
    final profile = route.elevationProfile;
    if (profile == null || profile.length < 2) return null;
    final hover = sampleRoutePointAtDistance(
      route.routeCoords,
      cumDist,
      profile,
      targetProfileDistM,
    );
    if (hover == null) return null;

    final totalCoordsM = cumDist.isNotEmpty ? cumDist.last : 0.0;
    final profileTotalM = profile.last.distanceM;
    final scale = totalCoordsM > 0 ? profileTotalM / totalCoordsM : 1.0;
    final liveProfileM = (progress.distanceDoneM * scale).clamp(
      0.0,
      profileTotalM,
    );
    final deltaProfileM = hover.distanceM - liveProfileM;
    final startM = math.min(liveProfileM, hover.distanceM);
    final endM = math.max(liveProfileM, hover.distanceM);
    final seg = computeSegmentStats(profile, startM, endM);
    final minutes = paceEstimator.estimateSegmentMinutes(
      distanceM: seg?.distanceM ?? deltaProfileM.abs(),
      ascentM: seg?.ascentM ?? 0,
      descentM: seg?.descentM ?? 0,
    );

    RouteProfilePlace? snapped;
    var bestPoiDelta = math.max(120.0, profileTotalM * 0.025);
    for (final poi in places) {
      final poiProfileM = poi.routeDistanceM * scale;
      final diff = (poiProfileM - hover.distanceM).abs();
      if (diff < bestPoiDelta) {
        bestPoiDelta = diff;
        snapped = poi;
      }
    }

    return ScrubPreview(
      targetDistanceM: hover.distanceM,
      targetCoord: hover.coord,
      targetElevationM: hover.elevationM,
      gradePct: hover.gradePct,
      deltaDistanceM: deltaProfileM,
      deltaAscentM: seg?.ascentM ?? 0,
      deltaDescentM: seg?.descentM ?? 0,
      estimatedMinutes: deltaProfileM >= 0 ? minutes : 0,
      eta: now.add(Duration(minutes: deltaProfileM >= 0 ? minutes : 0)),
      snappedPoi: snapped,
    );
  }

  static double computeDoneAscent(
    SavedRoute route,
    double totalCoordsM,
    double doneCoordsM,
  ) {
    final profile = route.elevationProfile;
    if (profile == null || profile.length < 2 || totalCoordsM <= 0) return 0;
    final profileDoneM = (doneCoordsM / totalCoordsM) * profile.last.distanceM;
    return computeSegmentStats(profile, 0, profileDoneM)?.ascentM ?? 0;
  }

  static NextPoiProgress? _resolveNextPoi({
    required List<RouteProfilePlace> places,
    required List<ElevationSample>? profile,
    required double doneCoordsM,
    required double scale,
    required double profileDoneM,
    required double profileTotalM,
    required RollingPaceEstimator paceEstimator,
  }) {
    for (final poi in places) {
      final aheadCoordsM = poi.routeDistanceM - doneCoordsM;
      if (aheadCoordsM <= 30.0) continue;
      final poiProfileM = (poi.routeDistanceM * scale).clamp(
        profileDoneM,
        profileTotalM,
      );
      final seg = computeSegmentStats(profile, profileDoneM, poiProfileM);
      final climbM = seg?.ascentM ?? 0.0;
      final descentM = seg?.descentM ?? 0.0;
      final minutes = paceEstimator.estimateSegmentMinutes(
        distanceM: aheadCoordsM,
        ascentM: climbM,
        descentM: descentM,
      );
      return NextPoiProgress(
        place: poi,
        distanceAheadM: aheadCoordsM,
        ascentAheadM: climbM,
        estimatedMinutesAhead: minutes,
      );
    }
    return null;
  }
}
