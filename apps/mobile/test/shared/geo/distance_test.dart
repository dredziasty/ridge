import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';

void main() {
  group('haversineDistanceM', () {
    test('returns zero for identical coordinates', () {
      const p = GeoCoord(lon: 19.95, lat: 49.25);
      expect(haversineDistanceM(p, p), closeTo(0, 1e-6));
    });

    test('matches exact great-circle distance between Zakopane and Rysy', () {
      const zakopane = GeoCoord(lon: 19.9496, lat: 49.2992);
      const rysy = GeoCoord(lon: 20.0881, lat: 49.1795);
      final dist = haversineDistanceM(zakopane, rysy);
      // Exact web TS haversineDistanceM([19.9496, 49.2992], [20.0881, 49.1795])
      expect(dist, closeTo(16681.116483392274, 1e-6));
    });
  });

  group('buildCumulativeDistancesM & sampleCoordAtDistance', () {
    const coords = <GeoCoord>[
      GeoCoord(lon: 19.90, lat: 49.20),
      GeoCoord(lon: 19.95, lat: 49.20),
      GeoCoord(lon: 19.95, lat: 49.25),
    ];

    test('builds monotonically increasing cumulative distances', () {
      final cum = buildCumulativeDistancesM(coords);
      expect(cum.length, 3);
      expect(cum[0], 0.0);
      expect(cum[1], greaterThan(3500));
      expect(cum[2], greaterThan(cum[1] + 5500));
    });

    test('handles empty coordinate list', () {
      expect(buildCumulativeDistancesM(const []), isEmpty);
      expect(sampleCoordAtDistance(const [], const [], 100), isNull);
    });

    test('interpolates midpoint and clamps out-of-range distances', () {
      final cum = buildCumulativeDistancesM(coords);
      expect(sampleCoordAtDistance(coords, cum, -50), coords.first);
      expect(sampleCoordAtDistance(coords, cum, cum.last + 500), coords.last);

      final midFirstSeg = sampleCoordAtDistance(coords, cum, cum[1] / 2);
      expect(midFirstSeg, isNotNull);
      expect(midFirstSeg!.lon, closeTo(19.925, 1e-5));
      expect(midFirstSeg.lat, closeTo(49.20, 1e-5));
    });
  });

  group('findNearestDistanceOnRoute & computeGeoBounds', () {
    const coords = <GeoCoord>[
      GeoCoord(lon: 20.00, lat: 49.20),
      GeoCoord(lon: 20.10, lat: 49.20),
    ];

    test('projects point onto nearest segment in profile distance space', () {
      final cum = buildCumulativeDistancesM(coords);
      final projected = findNearestDistanceOnRoute(
        coords,
        cum,
        10000.0,
        const GeoCoord(lon: 20.05, lat: 49.21),
      );
      expect(projected, isNotNull);
      expect(projected!, closeTo(5000.0, 25.0));
    });

    test('returns null on degenerate inputs', () {
      expect(
        findNearestDistanceOnRoute(
          const [GeoCoord(lon: 20, lat: 49)],
          const [0],
          1000,
          const GeoCoord(lon: 20, lat: 49),
        ),
        isNull,
      );
    });

    test('computes tight bounding box', () {
      final bounds = computeGeoBounds(const [
        GeoCoord(lon: 19.90, lat: 49.20),
        GeoCoord(lon: 20.12, lat: 49.15),
        GeoCoord(lon: 20.02, lat: 49.28),
      ]);
      expect(bounds, isNotNull);
      expect(bounds!.west, 19.90);
      expect(bounds.east, 20.12);
      expect(bounds.south, 49.15);
      expect(bounds.north, 49.28);
    });
  });
}
