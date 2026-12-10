import 'dart:math' as math;

import 'corridor_models.dart';
import 'distance.dart';
import 'trail_colors.dart';

export 'corridor_models.dart';

/// Default corridor buffer around a hiking route (1.5 km = 1500 m).
const double defaultCorridorBufferM = 1500.0;

/// Default Douglas-Peucker simplification tolerance (~200 m).
const double defaultCorridorSimplifyToleranceM = 200.0;

/// Default minimum and maximum raster basemap zoom levels for offline corridor packs.
const int defaultOfflineMinZoom = 10;
const int defaultOfflineMaxZoom = 15;

const double _metersPerDegLat = 111320.0;

/// Simplifies a route polyline using metric Douglas-Peucker (~[toleranceM] meters).
List<GeoCoord> simplifyPolylineDouglasPeucker(
  List<GeoCoord> coords, {
  double toleranceM = defaultCorridorSimplifyToleranceM,
}) {
  if (coords.length <= 2 || toleranceM <= 0) {
    return List<GeoCoord>.of(coords, growable: false);
  }

  final meanLat = coords.fold<double>(0.0, (s, c) => s + c.lat) / coords.length;
  final metersPerDegLon = math.max(
    1000.0,
    _metersPerDegLat * math.cos(meanLat * math.pi / 180.0).abs(),
  );
  final xs = [for (final c in coords) c.lon * metersPerDegLon];
  final ys = [for (final c in coords) c.lat * _metersPerDegLat];

  final keep = List<bool>.filled(coords.length, false)
    ..[0] = true
    ..[coords.length - 1] = true;
  final tolSq = toleranceM * toleranceM;
  final stack = <(int, int)>[(0, coords.length - 1)];

  while (stack.isNotEmpty) {
    final (start, end) = stack.removeLast();
    if (end - start <= 1) continue;
    final ax = xs[start], ay = ys[start];
    final abx = xs[end] - ax, aby = ys[end] - ay;
    final abLenSq = abx * abx + aby * aby;

    var maxDistSq = -1.0;
    var maxIdx = -1;
    for (var i = start + 1; i < end; i++) {
      final t = abLenSq > 1e-9
          ? (((xs[i] - ax) * abx + (ys[i] - ay) * aby) / abLenSq).clamp(
              0.0,
              1.0,
            )
          : 0.0;
      final dx = xs[i] - (ax + t * abx);
      final dy = ys[i] - (ay + t * aby);
      final dSq = dx * dx + dy * dy;
      if (dSq > maxDistSq) {
        maxDistSq = dSq;
        maxIdx = i;
      }
    }

    if (maxIdx != -1 && maxDistSq > tolSq) {
      keep[maxIdx] = true;
      stack
        ..add((start, maxIdx))
        ..add((maxIdx, end));
    }
  }

  return [
    for (var i = 0; i < coords.length; i++)
      if (keep[i]) coords[i],
  ];
}

/// Partitions a route polyline into compact overlapping corridor bounding boxes
/// buffered by [bufferM] meters (default 1.5 km) to cut tile count on diagonal hikes.
List<CorridorBox> buildCorridorBoxes(
  List<GeoCoord> coords, {
  double bufferM = defaultCorridorBufferM,
  double simplifyToleranceM = defaultCorridorSimplifyToleranceM,
  double maxSubSegmentM = 2000.0,
}) {
  if (coords.isEmpty) return const <CorridorBox>[];
  if (coords.length == 1) return <CorridorBox>[_bufferPoints(coords, bufferM)];

  final simplified = simplifyPolylineDouglasPeucker(
    coords,
    toleranceM: simplifyToleranceM,
  );

  final rawBoxes = <CorridorBox>[];
  for (var i = 0; i < simplified.length - 1; i++) {
    final a = simplified[i], b = simplified[i + 1];
    final steps = math.max(
      1,
      (haversineDistanceM(a, b) / maxSubSegmentM).ceil(),
    );
    for (var s = 0; s < steps; s++) {
      final t0 = s / steps, t1 = (s + 1) / steps;
      rawBoxes.add(
        _bufferPoints([_lerpCoord(a, b, t0), _lerpCoord(a, b, t1)], bufferM),
      );
    }
  }

  if (rawBoxes.length <= 1) return rawBoxes;
  final merged = <CorridorBox>[rawBoxes.first];
  for (var i = 1; i < rawBoxes.length; i++) {
    final prev = merged.last, next = rawBoxes[i];
    final combined = prev.merge(next);
    final unionArea =
        prev.areaDegSq + next.areaDegSq - prev.intersectionAreaDegSq(next);
    if (unionArea > 0 && combined.areaDegSq <= unionArea * 1.08) {
      merged[merged.length - 1] = combined;
    } else {
      merged.add(next);
    }
  }
  return merged;
}

/// Computes deterministic tile counts (deduplicated across overlapping boxes)
/// and realistic MB estimates for raster basemap + vector trail tiles.
CorridorEstimate estimateCorridorTiles({
  required List<GeoCoord> coords,
  required int providerMaxZoom,
  int minZoom = defaultOfflineMinZoom,
  int zoomCeiling = defaultOfflineMaxZoom,
  bool includeVectorTrails = true,
  double bufferM = defaultCorridorBufferM,
  String basemapGroup = 'topo',
  bool isRetinaTiles = false,
  int tileSize = 256,
}) {
  final effectiveRasterMax = math.max(
    minZoom,
    math.min(providerMaxZoom.clamp(minZoom, 18), zoomCeiling),
  );
  // MapLibre Native requests z+1 raster tiles for 256px sources up to source maxzoom.
  final fetchRasterMax = tileSize <= 256
      ? math.min(providerMaxZoom.clamp(minZoom, 18), effectiveRasterMax + 1)
      : effectiveRasterMax;
  final effectiveTrailsMax = includeVectorTrails
      ? math.max(minZoom, math.min(TrailColors.maxZoom, effectiveRasterMax))
      : minZoom - 1;
  final boxes = coords.isEmpty
      ? const <CorridorBox>[]
      : buildCorridorBoxes(coords, bufferM: bufferM);
  final rasterTiles = _countUniqueTiles(boxes, minZoom, fetchRasterMax);
  final trailTiles = includeVectorTrails
      ? _countUniqueTiles(boxes, minZoom, effectiveTrailsMax)
      : 0;
  final naive = coords.isEmpty
      ? const <CorridorBox>[]
      : [_bufferPoints(coords, bufferM)];
  final naiveTotal =
      _countUniqueTiles(naive, minZoom, fetchRasterMax) +
      (includeVectorTrails
          ? _countUniqueTiles(naive, minZoom, effectiveTrailsMax)
          : 0);
  final bytes =
      rasterTiles * _avgRasterTileBytes(basemapGroup, isRetinaTiles) +
      trailTiles * 6144;

  return CorridorEstimate(
    boxes: boxes,
    minZoom: minZoom,
    rasterMaxZoom: effectiveRasterMax,
    trailsMaxZoom: effectiveTrailsMax,
    includeVectorTrails: includeVectorTrails,
    rasterTileCount: rasterTiles,
    vectorTrailTileCount: trailTiles,
    estimatedBytes: bytes,
    naiveBboxTileCount: naiveTotal,
  );
}

GeoCoord _lerpCoord(GeoCoord a, GeoCoord b, double t) => GeoCoord(
  lon: a.lon + (b.lon - a.lon) * t,
  lat: a.lat + (b.lat - a.lat) * t,
);

int _avgRasterTileBytes(String group, bool isRetina) {
  if (isRetina) return 72 * 1024;
  final lower = group.toLowerCase();
  if (lower.contains('sat')) return 30 * 1024;
  return lower.contains('topo') ? 26 * 1024 : 18 * 1024;
}

CorridorBox _bufferPoints(List<GeoCoord> pts, double bufferM) {
  final bounds = computeGeoBounds(pts)!;
  final midLat = ((bounds.south + bounds.north) / 2.0).clamp(-85.0, 85.0);
  final cosLat = math.max(0.1, math.cos(midLat * math.pi / 180.0));
  final dLat = bufferM / _metersPerDegLat;
  final dLon = bufferM / (_metersPerDegLat * cosLat);
  return CorridorBox(
    west: (bounds.west - dLon).clamp(-179.999, 179.999),
    south: (bounds.south - dLat).clamp(-85.0511, 85.0511),
    east: (bounds.east + dLon).clamp(-179.999, 179.999),
    north: (bounds.north + dLat).clamp(-85.0511, 85.0511),
  );
}

int _countUniqueTiles(List<CorridorBox> boxes, int minZoom, int maxZoom) {
  if (boxes.isEmpty || maxZoom < minZoom) return 0;
  var total = 0;
  for (var z = minZoom; z <= maxZoom; z++) {
    final seen = <int>{};
    final n = 1 << z;
    for (final box in boxes) {
      final minX = _lonToX(box.west, n), maxX = _lonToX(box.east, n);
      final minY = _latToY(box.north, n), maxY = _latToY(box.south, n);
      for (var x = minX; x <= maxX; x++) {
        for (var y = minY; y <= maxY; y++) {
          seen.add(x * n + y);
        }
      }
    }
    total += seen.length;
  }
  return total;
}

int _lonToX(double lon, int n) =>
    (((lon + 180.0) / 360.0) * n).floor().clamp(0, n - 1);

int _latToY(double lat, int n) {
  final rad = lat.clamp(-85.05112878, 85.05112878) * math.pi / 180.0;
  final merc = math.log(math.tan(rad) + 1.0 / math.cos(rad));
  return (((1.0 - merc / math.pi) / 2.0) * n).floor().clamp(0, n - 1);
}
