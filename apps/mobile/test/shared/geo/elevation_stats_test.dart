import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';

void main() {
  // Golden reference profile matching apps/web/src/shared/geo/elevationStats.ts.
  const tatraProfile = <ElevationSample>[
    ElevationSample(distanceM: 0, elevationM: 980),
    ElevationSample(distanceM: 2500, elevationM: 1480),
    ElevationSample(distanceM: 5000, elevationM: 1980),
    ElevationSample(distanceM: 7500, elevationM: 1680),
    ElevationSample(distanceM: 10000, elevationM: 1080),
  ];

  group('computeElevationStats (web numeric parity)', () {
    test('returns null for null or empty profile', () {
      expect(computeElevationStats(null), isNull);
      expect(computeElevationStats(const []), isNull);
    });

    test('matches web ascent, descent, Naismith minutes, and GOT points', () {
      final stats = computeElevationStats(tatraProfile);
      expect(stats, isNotNull);
      expect(stats!.ascentM, closeTo(1000.0, 1e-6));
      expect(stats.descentM, closeTo(900.0, 1e-6));
      expect(stats.minElevM, 980.0);
      expect(stats.maxElevM, 1980.0);
      expect(stats.distanceM, 10000.0);
      // 10/4.2 + 1000/600 + 900/2400 = 4.422619... h => 265 min
      expect(stats.estimatedMinutes, 265);
      // round(10 + 1000/100) = 20 GOT pts
      expect(stats.gotPoints, 20);
    });

    test('matches web calculation on long Rysy-scale hike', () {
      const rysy = <ElevationSample>[
        ElevationSample(distanceM: 0, elevationM: 1049),
        ElevationSample(distanceM: 8750, elevationM: 2499),
        ElevationSample(distanceM: 17500, elevationM: 1049),
      ];
      final stats = computeElevationStats(rysy)!;
      expect(stats.ascentM, 1450.0);
      expect(stats.descentM, 1450.0);
      // 17.5/4.2 + 1450/600 + 1450/2400 = 7.1875 h => 431.25 min => 431
      expect(stats.estimatedMinutes, 431);
      // round(17.5 + 14.5) = 32
      expect(stats.gotPoints, 32);
    });

    test('enforces minimum 1 minute and 1 GOT point on tiny flat walk', () {
      const tiny = <ElevationSample>[
        ElevationSample(distanceM: 0, elevationM: 500),
        ElevationSample(distanceM: 20, elevationM: 500),
      ];
      final stats = computeElevationStats(tiny)!;
      expect(stats.estimatedMinutes, 1);
      expect(stats.gotPoints, 1);
    });
  });

  group('formatDuration', () {
    test('formats minutes, exact hours, and mixed durations like apps/web', () {
      expect(formatDuration(0), '1 min');
      expect(formatDuration(45), '45 min');
      expect(formatDuration(60), '1 h');
      expect(formatDuration(120), '2 h');
      expect(formatDuration(265), '4 h 25 min');
      expect(formatDuration(431), '7 h 11 min');
    });
  });

  group('sampleElevationAtDistance & sampleRoutePointAtDistance', () {
    test('interpolates elevation and clamps ends', () {
      expect(sampleElevationAtDistance(tatraProfile, -100), 980.0);
      expect(
        sampleElevationAtDistance(tatraProfile, 1250),
        closeTo(1230.0, 1e-6),
      );
      expect(sampleElevationAtDistance(tatraProfile, 5000), 1980.0);
      expect(sampleElevationAtDistance(tatraProfile, 99999), 1080.0);
    });

    test('computes coordinate, elevation, and smoothed slope grade', () {
      const coords = <GeoCoord>[
        GeoCoord(lon: 20.00, lat: 49.20),
        GeoCoord(lon: 20.05, lat: 49.20),
        GeoCoord(lon: 20.10, lat: 49.20),
      ];
      final cum = buildCumulativeDistancesM(coords);
      final climbPoint = sampleRoutePointAtDistance(
        coords,
        cum,
        tatraProfile,
        2500.0,
      );
      expect(climbPoint, isNotNull);
      expect(climbPoint!.elevationM, closeTo(1480.0, 1e-6));
      // Constant +500m per 2500m = +20.0% grade
      expect(climbPoint.gradePct, closeTo(20.0, 1e-4));
      expect(climbPoint.coord.lon, closeTo(20.025, 1e-3));

      final descentPoint = sampleRoutePointAtDistance(
        coords,
        cum,
        tatraProfile,
        8750.0,
      );
      expect(descentPoint, isNotNull);
      // Constant -600m per 2500m = -24.0% grade
      expect(descentPoint!.gradePct, closeTo(-24.0, 1e-4));
    });
  });

  group('computeSegmentStats', () {
    test(
      'slices arbitrary sub-segment and computes GOT and Naismith stats',
      () {
        // Slice 1000m..4000m => 3000m distance, +600m ascent, 0 descent
        final seg = computeSegmentStats(tatraProfile, 1000, 4000);
        expect(seg, isNotNull);
        expect(seg!.distanceM, closeTo(3000.0, 1e-6));
        expect(seg.ascentM, closeTo(600.0, 1e-6));
        expect(seg.descentM, closeTo(0.0, 1e-6));
        // 3/4.2 + 600/600 = 1.7142857 h => 103 min
        expect(seg.estimatedMinutes, 103);
        // round(3 + 6) = 9
        expect(seg.gotPoints, 9);
      },
    );

    test('returns zeroed metrics for zero-width slice', () {
      final seg = computeSegmentStats(tatraProfile, 2500, 2500);
      expect(seg, isNotNull);
      expect(seg!.distanceM, 0);
      expect(seg.ascentM, 0);
      expect(seg.gotPoints, 0);
    });
  });
}
