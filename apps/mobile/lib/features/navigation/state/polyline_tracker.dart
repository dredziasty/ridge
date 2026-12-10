import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';

/// Projected GPS match along a route polyline.
@immutable
class PolylineProjection {
  const PolylineProjection({
    required this.distanceAlongM,
    required this.crossTrackMeters,
    required this.nearestCoord,
    required this.segmentIndex,
    required this.segmentBearingDegrees,
  });

  final double distanceAlongM;
  final double crossTrackMeters;
  final GeoCoord nearestCoord;
  final int segmentIndex;
  final double segmentBearingDegrees;
}

/// Projects live GPS coordinates onto a route polyline using a forward-biased
/// progress window so loops (start ≈ end) and out-and-back trails progress cleanly
/// without premature jumps between outbound and return legs.
class PolylineTracker {
  const PolylineTracker({
    this.backWindowM = 150.0,
    this.forwardWindowM = 450.0,
    this.relocateCrossTrackThresholdM = 120.0,
    this.relocateGlobalMaxCrossTrackM = 35.0,
  });

  final double backWindowM;
  final double forwardWindowM;
  final double relocateCrossTrackThresholdM;
  final double relocateGlobalMaxCrossTrackM;

  /// Projects [position] onto [coords] given precomputed [cumulativeDistancesM].
  ///
  /// Pass [lastProgressM] from the previous fix to keep matching locked to the
  /// active forward-biased window. Optional [headingDegrees] breaks ties on
  /// overlapping out-and-back legs.
  PolylineProjection? project({
    required List<GeoCoord> coords,
    required List<double> cumulativeDistancesM,
    required GeoCoord position,
    double? lastProgressM,
    double? headingDegrees,
    double? extraForwardWindowM,
  }) {
    final n = coords.length;
    if (n < 2 || cumulativeDistancesM.length != n) return null;
    final totalM = cumulativeDistancesM.last;
    if (totalM <= 0) return null;

    if (lastProgressM == null) {
      return _searchRange(
        coords: coords,
        cumDist: cumulativeDistancesM,
        position: position,
        minDistM: 0,
        maxDistM: totalM,
        lastProgressM: null,
        headingDegrees: headingDegrees,
        preferStartOnTie: true,
      );
    }

    final clampedLast = lastProgressM.clamp(0.0, totalM);
    final forwardSpan = forwardWindowM + (extraForwardWindowM ?? 0.0);
    final windowMin = math.max(0.0, clampedLast - backWindowM);
    final windowMax = math.min(totalM, clampedLast + forwardSpan);

    final windowMatch = _searchRange(
      coords: coords,
      cumDist: cumulativeDistancesM,
      position: position,
      minDistM: windowMin,
      maxDistM: windowMax,
      lastProgressM: clampedLast,
      headingDegrees: headingDegrees,
      preferStartOnTie: false,
    );

    if (windowMatch == null) {
      return _searchRange(
        coords: coords,
        cumDist: cumulativeDistancesM,
        position: position,
        minDistM: 0,
        maxDistM: totalM,
        lastProgressM: clampedLast,
        headingDegrees: headingDegrees,
        preferStartOnTie: false,
      );
    }

    // Relocate globally only when the hiker is clearly far from the active window
    // and tightly aligned with another section of the trail (e.g. shortcut/resume).
    if (windowMatch.crossTrackMeters > relocateCrossTrackThresholdM) {
      final globalMatch = _searchRange(
        coords: coords,
        cumDist: cumulativeDistancesM,
        position: position,
        minDistM: 0,
        maxDistM: totalM,
        lastProgressM: clampedLast,
        headingDegrees: headingDegrees,
        preferStartOnTie: false,
      );
      if (globalMatch != null &&
          globalMatch.crossTrackMeters <= relocateGlobalMaxCrossTrackM &&
          globalMatch.crossTrackMeters < windowMatch.crossTrackMeters - 60.0) {
        return globalMatch;
      }
    }

    return windowMatch;
  }

  PolylineProjection? _searchRange({
    required List<GeoCoord> coords,
    required List<double> cumDist,
    required GeoCoord position,
    required double minDistM,
    required double maxDistM,
    required double? lastProgressM,
    required double? headingDegrees,
    required bool preferStartOnTie,
  }) {
    final n = coords.length;
    final totalM = cumDist.last;
    final cosLat = math.cos(position.lat * math.pi / 180.0);
    final px = position.lon * cosLat;
    final py = position.lat;

    PolylineProjection? best;
    var bestScore = double.infinity;

    for (var i = 0; i < n - 1; i++) {
      final segStartM = cumDist[i];
      final segEndM = cumDist[i + 1];
      if (segEndM < minDistM || segStartM > maxDistM) continue;

      final a = coords[i];
      final b = coords[i + 1];
      final ax = a.lon * cosLat;
      final ay = a.lat;
      final bx = b.lon * cosLat;
      final by = b.lat;

      final abx = bx - ax;
      final aby = by - ay;
      final abLenSq = abx * abx + aby * aby;
      final rawT = abLenSq > 1e-18
          ? (((px - ax) * abx + (py - ay) * aby) / abLenSq).clamp(0.0, 1.0)
          : 0.0;

      final segLen = segEndM - segStartM;
      var t = rawT;
      if (segLen > 1e-6) {
        final minT = ((minDistM - segStartM) / segLen).clamp(0.0, 1.0);
        final maxT = ((maxDistM - segStartM) / segLen).clamp(0.0, 1.0);
        t = rawT.clamp(minT, maxT);
      }

      final projected = GeoCoord(
        lon: a.lon + (b.lon - a.lon) * t,
        lat: a.lat + (b.lat - a.lat) * t,
      );
      final distAlong = segStartM + t * segLen;
      final crossTrack = haversineDistanceM(position, projected);
      final segBearing = initialBearingDegrees(a, b);

      var score = crossTrack;
      if (preferStartOnTie && totalM > 0) {
        // On initial GPS lock (e.g. loop trailhead where start ≈ end), slightly
        // prefer earlier route progress when cross-track distances effectively tie.
        score += (distAlong / totalM) * 18.0;
      } else if (lastProgressM != null) {
        final delta = distAlong - lastProgressM;
        if (delta < -8.0) {
          // Mild backward penalty prevents oscillation onto an opposing leg near a turnaround.
          score += math.min(24.0, (-delta) * 0.2);
        } else if (delta > 0) {
          // Small smooth distance cost prefers the nearer forward point over distant crossings.
          score += math.min(8.0, delta * 0.015);
        }
      }

      if (headingDegrees != null && crossTrack <= 35.0) {
        final angleDiff = shortestAngleDeltaDegrees(
          headingDegrees,
          segBearing,
        ).abs();
        score += (angleDiff / 180.0) * 12.0;
      }

      if (score < bestScore) {
        bestScore = score;
        best = PolylineProjection(
          distanceAlongM: distAlong,
          crossTrackMeters: crossTrack,
          nearestCoord: projected,
          segmentIndex: i,
          segmentBearingDegrees: segBearing,
        );
      }
    }

    return best;
  }
}
