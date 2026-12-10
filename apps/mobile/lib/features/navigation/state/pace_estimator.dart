import 'dart:collection';
import 'dart:math' as math;

import '../../../shared/geo/elevation_stats.dart';

class _PaceSample {
  const _PaceSample({
    required this.timestamp,
    required this.distanceM,
    required this.ascentM,
  });

  final DateTime timestamp;
  final double distanceM;
  final double ascentM;
}

/// Blends standard Naismith mountain hiking estimates with a bounded rolling
/// pace factor derived from the hiker's recent forward movement.
class RollingPaceEstimator {
  RollingPaceEstimator({
    this.windowDuration = const Duration(minutes: 15),
    this.minSampleDistanceM = 300.0,
    this.minSampleDuration = const Duration(minutes: 3),
  });

  final Duration windowDuration;
  final double minSampleDistanceM;
  final Duration minSampleDuration;
  final Queue<_PaceSample> _samples = Queue<_PaceSample>();

  void reset() => _samples.clear();

  void recordSample({
    required DateTime timestamp,
    required double distanceDoneM,
    required double ascentDoneM,
  }) {
    if (_samples.isNotEmpty && timestamp.isBefore(_samples.last.timestamp)) {
      return;
    }
    _samples.addLast(
      _PaceSample(
        timestamp: timestamp,
        distanceM: distanceDoneM,
        ascentM: ascentDoneM,
      ),
    );
    final cutoff = timestamp.subtract(windowDuration);
    while (_samples.length > 2 && _samples.first.timestamp.isBefore(cutoff)) {
      _samples.removeFirst();
    }
  }

  /// Returns a blended pace multiplier (1.0 = pure Naismith).
  double currentPaceFactor() {
    if (_samples.length < 2) return 1.0;
    final first = _samples.first;
    final last = _samples.last;
    final elapsed = last.timestamp.difference(first.timestamp);
    final movedM = last.distanceM - first.distanceM;
    if (elapsed < minSampleDuration || movedM < minSampleDistanceM) {
      return 1.0;
    }

    final climbM = math.max(0.0, last.ascentM - first.ascentM);
    final naismithHours = (movedM / 1000.0) / 4.2 + climbM / 600.0;
    final naismithMin = naismithHours * 60.0;
    if (naismithMin <= 0.5) return 1.0;

    final observedMin = elapsed.inSeconds / 60.0;
    final rawRatio = (observedMin / naismithMin).clamp(0.6, 1.8);
    // Blend 50/50 with Naismith so brief rests or scrambles remain realistic.
    return 0.5 + 0.5 * rawRatio;
  }

  /// Estimates hiking minutes for a segment using Naismith + current rolling pace.
  int estimateSegmentMinutes({
    required double distanceM,
    required double ascentM,
    required double descentM,
  }) {
    if (distanceM <= 1.0 && ascentM <= 1.0 && descentM <= 1.0) return 0;
    final naismithHours =
        (distanceM / 1000.0) / 4.2 + ascentM / 600.0 + descentM / 2400.0;
    final adjustedMin = naismithHours * 60.0 * currentPaceFactor();
    return math.max(1, adjustedMin.round());
  }

  /// Convenience wrapper over [computeSegmentStats] applying the rolling pace multiplier.
  int estimateProfileSliceMinutes(
    List<ElevationSample>? profile,
    double startM,
    double endM,
  ) {
    final s = math.min(startM, endM);
    final e = math.max(startM, endM);
    final seg = computeSegmentStats(profile, s, e);
    if (seg == null) {
      return estimateSegmentMinutes(distanceM: e - s, ascentM: 0, descentM: 0);
    }
    return estimateSegmentMinutes(
      distanceM: seg.distanceM,
      ascentM: seg.ascentM,
      descentM: seg.descentM,
    );
  }
}
