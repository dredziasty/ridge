import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/navigation/state/polyline_tracker.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';

void main() {
  const tracker = PolylineTracker();

  group('PolylineTracker — straight trail', () {
    // Eastbound straight trail (~1.45 km at lat 49.25°).
    const coords = <GeoCoord>[
      GeoCoord(lon: 20.000, lat: 49.250),
      GeoCoord(lon: 20.010, lat: 49.250),
      GeoCoord(lon: 20.020, lat: 49.250),
    ];
    final cum = buildCumulativeDistancesM(coords);

    test('projects midpoint accurately with near-zero cross-track', () {
      final p = tracker.project(
        coords: coords,
        cumulativeDistancesM: cum,
        position: const GeoCoord(lon: 20.010, lat: 49.250),
      );
      expect(p, isNotNull);
      expect(p!.distanceAlongM, closeTo(cum[1], 1.0));
      expect(p.crossTrackMeters, lessThan(1.0));
    });

    test('computes cross-track distance for offset hiker', () {
      // ~111 m north of the trail midpoint.
      final p = tracker.project(
        coords: coords,
        cumulativeDistancesM: cum,
        position: const GeoCoord(lon: 20.010, lat: 49.251),
        lastProgressM: cum[1] - 50,
      );
      expect(p, isNotNull);
      expect(p!.crossTrackMeters, closeTo(111.2, 3.0));
      expect(p.distanceAlongM, closeTo(cum[1], 5.0));
    });
  });

  group('PolylineTracker — loop trail (start ≈ end)', () {
    // Rectangular mountain loop ~3 km perimeter, start == end.
    const loop = <GeoCoord>[
      GeoCoord(lon: 20.000, lat: 49.250),
      GeoCoord(lon: 20.010, lat: 49.250),
      GeoCoord(lon: 20.010, lat: 49.257),
      GeoCoord(lon: 20.000, lat: 49.257),
      GeoCoord(lon: 20.000, lat: 49.250),
    ];
    final cum = buildCumulativeDistancesM(loop);
    final totalM = cum.last;

    test('initial lock at loop trailhead snaps to start (0 m), not end', () {
      final p = tracker.project(
        coords: loop,
        cumulativeDistancesM: cum,
        position: const GeoCoord(lon: 20.000, lat: 49.250),
      );
      expect(p, isNotNull);
      expect(p!.distanceAlongM, lessThan(25.0));
    });

    test('progresses cleanly around loop without premature jump to finish', () {
      double? progress = 0.0;
      const waypoints = <GeoCoord>[
        GeoCoord(lon: 20.0005, lat: 49.250),
        GeoCoord(lon: 20.004, lat: 49.250),
        GeoCoord(lon: 20.008, lat: 49.250),
        GeoCoord(lon: 20.010, lat: 49.252),
        GeoCoord(lon: 20.010, lat: 49.255),
        GeoCoord(lon: 20.007, lat: 49.257),
        GeoCoord(lon: 20.002, lat: 49.257),
        GeoCoord(lon: 20.000, lat: 49.254),
        GeoCoord(lon: 20.000, lat: 49.251),
        GeoCoord(lon: 20.000, lat: 49.2501),
      ];

      for (final wp in waypoints) {
        final p = tracker.project(
          coords: loop,
          cumulativeDistancesM: cum,
          position: wp,
          lastProgressM: progress,
        );
        expect(p, isNotNull);
        expect(p!.distanceAlongM, greaterThanOrEqualTo(progress! - 5.0));
        progress = p.distanceAlongM;
      }

      // Arriving back at trailhead finishes near totalM instead of resetting to 0.
      expect(progress!, greaterThan(totalM - 40.0));
    });
  });

  group('PolylineTracker — out-and-back trail', () {
    // Exact overlapping outbound + return leg (~1.45 km each way = ~2.9 km total).
    const outAndBack = <GeoCoord>[
      GeoCoord(lon: 20.000, lat: 49.250),
      GeoCoord(lon: 20.005, lat: 49.250),
      GeoCoord(lon: 20.010, lat: 49.250),
      GeoCoord(lon: 20.015, lat: 49.250),
      GeoCoord(lon: 20.020, lat: 49.250), // turnaround
      GeoCoord(lon: 20.015, lat: 49.250),
      GeoCoord(lon: 20.010, lat: 49.250),
      GeoCoord(lon: 20.005, lat: 49.250),
      GeoCoord(lon: 20.000, lat: 49.250),
    ];
    final cum = buildCumulativeDistancesM(outAndBack);
    final turnaroundM = cum[4];
    final totalM = cum.last;

    test('advances monotonically through turnaround onto return leg', () {
      var progress = 0.0;

      // Outbound eastbound fixes (heading ~90°).
      for (final lon in [20.003, 20.008, 20.013, 20.018, 20.0198]) {
        final p = tracker.project(
          coords: outAndBack,
          cumulativeDistancesM: cum,
          position: GeoCoord(lon: lon, lat: 49.250),
          lastProgressM: progress,
          headingDegrees: 90.0,
        );
        expect(p, isNotNull);
        expect(p!.distanceAlongM, lessThanOrEqualTo(turnaroundM + 5.0));
        expect(p.distanceAlongM, greaterThan(progress));
        progress = p.distanceAlongM;
      }

      // Return westbound fixes (heading ~270°).
      for (final lon in [20.018, 20.013, 20.008, 20.003, 20.0002]) {
        final p = tracker.project(
          coords: outAndBack,
          cumulativeDistancesM: cum,
          position: GeoCoord(lon: lon, lat: 49.250),
          lastProgressM: progress,
          headingDegrees: 270.0,
        );
        expect(p, isNotNull);
        expect(p!.distanceAlongM, greaterThan(turnaroundM));
        expect(p.distanceAlongM, greaterThan(progress));
        progress = p.distanceAlongM;
      }

      expect(progress, greaterThan(totalM - 30.0));
    });
  });
}
