import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/navigation/state/off_route_detector.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';

void main() {
  final t0 = DateTime.utc(2026, 8, 15, 10, 0, 0);
  const trailPoint = GeoCoord(lon: 20.000, lat: 49.250);
  // ~60 m south of trailPoint -> return bearing should point ~North (0° / 360°).
  const southOffPoint = GeoCoord(lon: 20.000, lat: 49.24946);
  // ~60 m west of trailPoint -> return bearing should point ~East (~90°).
  const westOffPoint = GeoCoord(lon: 19.99917, lat: 49.250);

  test('triggers off-route only after 8 s confirmation hysteresis', () {
    final detector = OffRouteDetector(thresholdMeters: 45.0);

    final e0 = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 60.0,
      accuracyMeters: 10.0,
      timestamp: t0,
    );
    expect(e0.state.isOffRoute, isFalse);
    expect(e0.state.isPendingConfirmation, isTrue);
    expect(e0.shouldTriggerAlert, isFalse);

    final e7 = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 60.0,
      accuracyMeters: 10.0,
      timestamp: t0.add(const Duration(seconds: 7)),
    );
    expect(e7.state.isOffRoute, isFalse);
    expect(e7.shouldTriggerAlert, isFalse);

    final e8 = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 62.0,
      accuracyMeters: 8.0,
      timestamp: t0.add(const Duration(seconds: 8)),
    );
    expect(e8.state.isOffRoute, isTrue);
    expect(e8.shouldTriggerAlert, isTrue);
    expect(e8.state.distanceMeters, 62.0);
  });

  test('ignores noisy fixes with accuracy > 25 m or null accuracy', () {
    final detector = OffRouteDetector(thresholdMeters: 45.0);

    final noisy = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 85.0,
      accuracyMeters: 32.0,
      timestamp: t0,
    );
    expect(noisy.ignoredForAccuracy, isTrue);
    expect(noisy.state.isOffRoute, isFalse);
    expect(noisy.state.isPendingConfirmation, isFalse);

    final nullAcc = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 85.0,
      accuracyMeters: null,
      timestamp: t0.add(const Duration(seconds: 15)),
    );
    expect(nullAcc.ignoredForAccuracy, isTrue);
    expect(nullAcc.state.isOffRoute, isFalse);
  });

  test('clears off-route when hiker returns within exit hysteresis', () {
    final detector = OffRouteDetector(thresholdMeters: 45.0);

    detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 60.0,
      accuracyMeters: 8.0,
      timestamp: t0,
    );
    final triggered = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 60.0,
      accuracyMeters: 8.0,
      timestamp: t0.add(const Duration(seconds: 9)),
    );
    expect(triggered.state.isOffRoute, isTrue);

    // Still at 40 m (> 33.75 m exit hysteresis) -> stays off-route without flapping.
    final edge = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 40.0,
      accuracyMeters: 8.0,
      timestamp: t0.add(const Duration(seconds: 12)),
    );
    expect(edge.state.isOffRoute, isTrue);

    // Returns to 20 m -> clears off-route cleanly.
    final back = detector.evaluate(
      userCoord: trailPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 20.0,
      accuracyMeters: 8.0,
      timestamp: t0.add(const Duration(seconds: 16)),
    );
    expect(back.state.isOffRoute, isFalse);
    expect(back.shouldTriggerAlert, isFalse);
  });

  test('computes accurate geodesic return bearing back to trail', () {
    final detector = OffRouteDetector(thresholdMeters: 45.0);

    final southEval = detector.evaluate(
      userCoord: southOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 60.0,
      accuracyMeters: 5.0,
      timestamp: t0,
    );
    // North is 0° (or very close to 360°).
    final northDelta = shortestAngleDeltaDegrees(
      southEval.state.returnBearingDegrees,
      0.0,
    ).abs();
    expect(northDelta, lessThan(2.0));

    final westEval = detector.evaluate(
      userCoord: westOffPoint,
      nearestRouteCoord: trailPoint,
      crossTrackMeters: 60.0,
      accuracyMeters: 5.0,
      timestamp: t0.add(const Duration(seconds: 1)),
    );
    expect(westEval.state.returnBearingDegrees, closeTo(90.0, 2.0));
  });

  test(
    'suppresses repeat alerts when muted and clamps configurable threshold',
    () {
      final detector = OffRouteDetector(thresholdMeters: 10.0);
      expect(detector.thresholdMeters, 25.0);
      detector.setThreshold(200.0);
      expect(detector.thresholdMeters, 100.0);
      detector.setThreshold(45.0);

      detector.evaluate(
        userCoord: southOffPoint,
        nearestRouteCoord: trailPoint,
        crossTrackMeters: 70.0,
        accuracyMeters: 6.0,
        timestamp: t0,
      );
      detector.evaluate(
        userCoord: southOffPoint,
        nearestRouteCoord: trailPoint,
        crossTrackMeters: 70.0,
        accuracyMeters: 6.0,
        timestamp: t0.add(const Duration(seconds: 8)),
      );

      detector.setMuted(true);
      final mutedLater = detector.evaluate(
        userCoord: southOffPoint,
        nearestRouteCoord: trailPoint,
        crossTrackMeters: 70.0,
        accuracyMeters: 6.0,
        timestamp: t0.add(const Duration(seconds: 60)),
      );
      expect(mutedLater.state.isOffRoute, isTrue);
      expect(mutedLater.shouldTriggerAlert, isFalse);
    },
  );
}
