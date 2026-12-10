import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'distance.dart';

/// Single distance/elevation sample along a route profile (matches web `ElevationSample`).
@immutable
class ElevationSample {
  const ElevationSample({required this.distanceM, required this.elevationM});

  final double distanceM;
  final double elevationM;

  @override
  bool operator ==(Object other) {
    return other is ElevationSample &&
        other.distanceM == distanceM &&
        other.elevationM == elevationM;
  }

  @override
  int get hashCode => Object.hash(distanceM, elevationM);
}

/// Aggregated elevation, Naismith hiking time, and Polish PTTK GOT metrics.
@immutable
class ElevationStats {
  const ElevationStats({
    required this.ascentM,
    required this.descentM,
    required this.minElevM,
    required this.maxElevM,
    required this.distanceM,
    required this.estimatedMinutes,
    required this.gotPoints,
  });

  final double ascentM;
  final double descentM;
  final double minElevM;
  final double maxElevM;
  final double distanceM;
  final int estimatedMinutes;
  final int gotPoints;
}

/// Sampled route point at a scrubbed profile distance with smoothed local slope grade.
@immutable
class RouteHoverPoint {
  const RouteHoverPoint({
    required this.coord,
    required this.distanceM,
    required this.elevationM,
    required this.gradePct,
  });

  final GeoCoord coord;
  final double distanceM;
  final double elevationM;
  final double gradePct;
}

/// Aggregated metrics for a sub-segment `[startDistM, endDistM]` of an elevation profile.
@immutable
class SegmentStats {
  const SegmentStats({
    required this.distanceM,
    required this.ascentM,
    required this.descentM,
    required this.estimatedMinutes,
    required this.gotPoints,
  });

  final double distanceM;
  final double ascentM;
  final double descentM;
  final int estimatedMinutes;
  final int gotPoints;
}

/// Computes ascent, descent, elevation extrema, Naismith estimate, and PTTK GOT points.
/// Exact Dart port of `apps/web/src/shared/geo/elevationStats.ts`.
ElevationStats? computeElevationStats(List<ElevationSample>? profile) {
  if (profile == null || profile.isEmpty) return null;

  var ascentM = 0.0;
  var descentM = 0.0;
  var minElevM = profile.first.elevationM;
  var maxElevM = profile.first.elevationM;

  for (var i = 1; i < profile.length; i++) {
    final prev = profile[i - 1].elevationM;
    final curr = profile[i].elevationM;
    final delta = curr - prev;
    if (delta > 0) {
      ascentM += delta;
    } else {
      descentM += -delta;
    }
    if (curr < minElevM) minElevM = curr;
    if (curr > maxElevM) maxElevM = curr;
  }

  final distanceM = math.max(0.0, profile.last.distanceM);
  final distanceKm = distanceM / 1000.0;

  // Naismith-style mountain hiking time estimate:
  // ~4.2 km/h flat pace + 600 m/h climbing + slight steep-descent overhead.
  final hours = distanceKm / 4.2 + ascentM / 600.0 + descentM / 2400.0;
  final estimatedMinutes = math.max(1, (hours * 60.0).round());

  // Polish PTTK GOT points: 1 pt per km + 1 pt per 100 m elevation gain.
  final gotPoints = math.max(1, (distanceKm + ascentM / 100.0).round());

  return ElevationStats(
    ascentM: ascentM,
    descentM: descentM,
    minElevM: minElevM,
    maxElevM: maxElevM,
    distanceM: distanceM,
    estimatedMinutes: estimatedMinutes,
    gotPoints: gotPoints,
  );
}

/// Formats hiking duration in minutes identically to `apps/web` (`45 min`, `2 h`, `2 h 15 min`).
String formatDuration(num minutes) {
  final rounded = math.max(1, minutes.round());
  final h = rounded ~/ 60;
  final m = rounded % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '$h h';
  return '$h h $m min';
}

/// Binary-search linear interpolation of elevation at [targetDistanceM].
double sampleElevationAtDistance(
  List<ElevationSample> profile,
  double targetDistanceM,
) {
  final n = profile.length;
  if (n == 0) return 0;
  if (n == 1 || targetDistanceM <= profile.first.distanceM) {
    return profile.first.elevationM;
  }
  if (targetDistanceM >= profile.last.distanceM) {
    return profile.last.elevationM;
  }

  var lo = 0;
  var hi = n - 1;
  while (lo + 1 < hi) {
    final mid = (lo + hi) >> 1;
    if (profile[mid].distanceM <= targetDistanceM) {
      lo = mid;
    } else {
      hi = mid;
    }
  }

  final a = profile[lo];
  final b = profile[hi];
  final span = b.distanceM - a.distanceM;
  if (span <= 1e-6) return a.elevationM;
  final t = (targetDistanceM - a.distanceM) / span;
  return a.elevationM + (b.elevationM - a.elevationM) * t;
}

/// Samples coordinate, elevation, and smoothed slope grade at [targetDistanceM].
RouteHoverPoint? sampleRoutePointAtDistance(
  List<GeoCoord> coords,
  List<double> cumulativeDistancesM,
  List<ElevationSample> profile,
  double targetDistanceM,
) {
  if (coords.length < 2 || profile.length < 2) return null;

  final totalProfileM = profile.last.distanceM;
  final totalCoordsM = cumulativeDistancesM.isNotEmpty
      ? cumulativeDistancesM.last
      : 0.0;
  if (totalProfileM <= 0 || totalCoordsM <= 0) return null;

  final clampedM = targetDistanceM.clamp(0.0, totalProfileM);
  final elevationM = sampleElevationAtDistance(profile, clampedM);

  // Smooth grade over ~100 m window to avoid DEM quantization noise.
  final halfWindow = math.min(60.0, math.max(20.0, totalProfileM * 0.01));
  final dBefore = math.max(0.0, clampedM - halfWindow);
  final dAfter = math.min(totalProfileM, clampedM + halfWindow);
  final dSpan = dAfter - dBefore;
  final gradePct = dSpan > 1.0
      ? ((sampleElevationAtDistance(profile, dAfter) -
                    sampleElevationAtDistance(profile, dBefore)) /
                dSpan) *
            100.0
      : 0.0;

  final mappedCoordsDist = (clampedM / totalProfileM) * totalCoordsM;
  final coord = sampleCoordAtDistance(
    coords,
    cumulativeDistancesM,
    mappedCoordsDist,
  );
  if (coord == null) return null;

  return RouteHoverPoint(
    coord: coord,
    distanceM: clampedM,
    elevationM: elevationM,
    gradePct: gradePct,
  );
}

/// Computes distance, ascent, descent, Naismith time, and GOT points for a profile slice.
SegmentStats? computeSegmentStats(
  List<ElevationSample>? profile,
  double startDistM,
  double endDistM,
) {
  if (profile == null || profile.length < 2) return null;
  final totalM = profile.last.distanceM;
  final s = startDistM.clamp(0.0, totalM);
  final e = endDistM.clamp(s, totalM);
  final distanceM = e - s;
  if (distanceM <= 0) {
    return const SegmentStats(
      distanceM: 0,
      ascentM: 0,
      descentM: 0,
      estimatedMinutes: 0,
      gotPoints: 0,
    );
  }

  final sliced = <ElevationSample>[
    ElevationSample(
      distanceM: 0,
      elevationM: sampleElevationAtDistance(profile, s),
    ),
  ];
  for (final pt in profile) {
    if (pt.distanceM > s && pt.distanceM < e) {
      sliced.add(
        ElevationSample(distanceM: pt.distanceM - s, elevationM: pt.elevationM),
      );
    }
  }
  sliced.add(
    ElevationSample(
      distanceM: distanceM,
      elevationM: sampleElevationAtDistance(profile, e),
    ),
  );

  final stats = computeElevationStats(sliced);
  if (stats == null) return null;

  return SegmentStats(
    distanceM: distanceM,
    ascentM: stats.ascentM,
    descentM: stats.descentM,
    estimatedMinutes: stats.estimatedMinutes,
    gotPoints: stats.gotPoints,
  );
}
