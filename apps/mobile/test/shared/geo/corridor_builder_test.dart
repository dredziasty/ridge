import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/geo/corridor_builder.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/trail_colors.dart';

void main() {
  group('simplifyPolylineDouglasPeucker', () {
    test('returns copy for <= 2 points or non-positive tolerance', () {
      const pts = [
        GeoCoord(lon: 20.0, lat: 49.2),
        GeoCoord(lon: 20.1, lat: 49.3),
      ];
      expect(simplifyPolylineDouglasPeucker(pts), pts);
      expect(simplifyPolylineDouglasPeucker(const []), isEmpty);
      expect(
        simplifyPolylineDouglasPeucker([
          const GeoCoord(lon: 20.0, lat: 49.2),
          const GeoCoord(lon: 20.05, lat: 49.25),
          const GeoCoord(lon: 20.1, lat: 49.3),
        ], toleranceM: 0).length,
        3,
      );
    });

    test(
      'drops noisy micro-deviations within 200 m and preserves sharp bends',
      () {
        // Two diagonal legs meeting at a 1.6 km north bend, with ~35 m jitter along each leg.
        final coords = <GeoCoord>[
          const GeoCoord(lon: 20.000, lat: 49.2000),
          const GeoCoord(lon: 20.010, lat: 49.2053), // ~33 m off leg 1
          const GeoCoord(lon: 20.020, lat: 49.2097), // ~33 m off leg 1
          const GeoCoord(lon: 20.030, lat: 49.2150), // ~1.6 km north bend
          const GeoCoord(lon: 20.045, lat: 49.2078), // ~33 m off leg 2
          const GeoCoord(lon: 20.060, lat: 49.2000),
        ];

        final simplified = simplifyPolylineDouglasPeucker(coords);
        expect(simplified.length, 3);
        expect(simplified.first, coords.first);
        expect(simplified[1], coords[3]);
        expect(simplified.last, coords.last);
      },
    );
  });

  group('buildCorridorBoxes & estimateCorridorTiles', () {
    test('handles empty and single-point routes safely', () {
      expect(buildCorridorBoxes(const []), isEmpty);
      final single = buildCorridorBoxes(const [GeoCoord(lon: 20.0, lat: 49.2)]);
      expect(single.length, 1);
      expect(single.first.west, lessThan(20.0));
      expect(single.first.east, greaterThan(20.0));
      expect(single.first.south, lessThan(49.2));
      expect(single.first.north, greaterThan(49.2));

      final emptyEstimate = estimateCorridorTiles(
        coords: const [],
        providerMaxZoom: 16,
      );
      expect(emptyEstimate.boxes, isEmpty);
      expect(emptyEstimate.totalTileCount, 0);
      expect(emptyEstimate.estimatedBytes, 0);
      expect(emptyEstimate.savingsRatio, 0.0);
    });

    test(
      'cuts tile count by >= 60% vs naive full BBOX on a 28 km diagonal mountain traverse',
      () {
        // ~28 km SW -> NE diagonal across Tatra ridge (~20 km east, ~20 km north).
        final coords = List<GeoCoord>.generate(
          40,
          (i) => GeoCoord(
            lon: 19.90 + (i / 39.0) * 0.28,
            lat: 49.12 + (i / 39.0) * 0.18,
          ),
        );

        final estimate = estimateCorridorTiles(
          coords: coords,
          providerMaxZoom: 16,
          minZoom: 10,
          zoomCeiling: 15,
          includeVectorTrails: true,
          basemapGroup: 'topo',
        );

        expect(estimate.boxes.length, greaterThanOrEqualTo(6));
        expect(estimate.rasterMaxZoom, 15);
        expect(estimate.trailsMaxZoom, TrailColors.maxZoom);
        expect(estimate.rasterTileCount, greaterThan(0));
        expect(estimate.vectorTrailTileCount, greaterThan(0));
        expect(estimate.totalTileCount, lessThan(estimate.naiveBboxTileCount));
        expect(estimate.savingsRatio, greaterThanOrEqualTo(0.60));
        expect(estimate.estimatedMb, greaterThan(1.0));
      },
    );

    test(
      'merges axis-aligned east-west segments into compact corridor boxes',
      () {
        // Purely east-west 12 km traverse — adjacent boxes merge with zero wasted corner area.
        final coords = List<GeoCoord>.generate(
          20,
          (i) => GeoCoord(lon: 20.00 + i * 0.008, lat: 49.20),
        );
        final boxes = buildCorridorBoxes(coords);
        expect(boxes.length, lessThanOrEqualTo(2));
      },
    );

    test('clamps raster maxZoom to providerMaxZoom and zoomCeiling', () {
      final coords = List<GeoCoord>.generate(
        8,
        (i) => GeoCoord(lon: 20.00 + i * 0.01, lat: 49.20 + i * 0.008),
      );

      final cappedByProvider = estimateCorridorTiles(
        coords: coords,
        providerMaxZoom: 13,
        zoomCeiling: 15,
        includeVectorTrails: true,
      );
      expect(cappedByProvider.rasterMaxZoom, 13);
      expect(cappedByProvider.trailsMaxZoom, 13);

      final cappedByCeiling = estimateCorridorTiles(
        coords: coords,
        providerMaxZoom: 18,
        zoomCeiling: 14,
        includeVectorTrails: false,
      );
      expect(cappedByCeiling.rasterMaxZoom, 14);
      expect(cappedByCeiling.vectorTrailTileCount, 0);
      expect(cappedByCeiling.includeVectorTrails, isFalse);

      final sat = estimateCorridorTiles(
        coords: coords,
        providerMaxZoom: 16,
        zoomCeiling: 14,
        includeVectorTrails: false,
        basemapGroup: 'satellite',
      );
      final osm = estimateCorridorTiles(
        coords: coords,
        providerMaxZoom: 16,
        zoomCeiling: 14,
        includeVectorTrails: false,
        basemapGroup: 'osm',
      );
      expect(sat.estimatedBytes, greaterThan(osm.estimatedBytes));
    });

    test('round-trips CorridorBox list through JSON cleanly', () {
      const boxes = [
        CorridorBox(west: 19.95, south: 49.15, east: 20.05, north: 49.22),
        CorridorBox(west: 20.02, south: 49.19, east: 20.12, north: 49.28),
      ];
      final raw = encodeCorridorBoxesJson(boxes);
      expect(decodeCorridorBoxesJson(raw), boxes);
      expect(decodeCorridorBoxesJson('invalid-json'), isEmpty);

      // Verify intersection area helper matches exact overlap rectangle
      final overlap = boxes[0].intersectionAreaDegSq(boxes[1]);
      expect(overlap, closeTo(0.03 * 0.03, 1e-9));
      expect(math.max(0.0, overlap), greaterThan(0));
    });
  });
}
