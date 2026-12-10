import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Mean Earth radius in meters (matches `apps/web/src/shared/geo/distance.ts`).
const double earthRadiusM = 6371000.0;

/// Immutable WGS-84 geographic coordinate (`[lon, lat]` order on wire).
@immutable
class GeoCoord {
  const GeoCoord({required this.lon, required this.lat});

  final double lon;
  final double lat;

  @override
  bool operator ==(Object other) {
    return other is GeoCoord && other.lon == lon && other.lat == lat;
  }

  @override
  int get hashCode => Object.hash(lon, lat);

  @override
  String toString() => 'GeoCoord(lon: $lon, lat: $lat)';
}

/// Immutable geographic bounding box in WGS-84 degrees.
@immutable
class GeoBounds {
  const GeoBounds({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  final double west;
  final double south;
  final double east;
  final double north;

  GeoCoord get center =>
      GeoCoord(lon: (west + east) / 2, lat: (south + north) / 2);

  @override
  bool operator ==(Object other) {
    return other is GeoBounds &&
        other.west == west &&
        other.south == south &&
        other.east == east &&
        other.north == north;
  }

  @override
  int get hashCode => Object.hash(west, south, east, north);
}

double _toRad(double deg) => (deg * math.pi) / 180.0;

/// Great-circle Haversine distance in meters between two WGS-84 coordinates.
double haversineDistanceM(GeoCoord a, GeoCoord b) {
  final dLat = _toRad(b.lat - a.lat);
  final dLon = _toRad(b.lon - a.lon);
  final lat1 = _toRad(a.lat);
  final lat2 = _toRad(b.lat);
  final sinHalfLat = math.sin(dLat / 2);
  final sinHalfLon = math.sin(dLon / 2);
  final h =
      sinHalfLat * sinHalfLat +
      math.cos(lat1) * math.cos(lat2) * sinHalfLon * sinHalfLon;
  return 2 * earthRadiusM * math.asin(math.min(1.0, math.sqrt(h)));
}

/// Initial great-circle compass bearing in degrees `[0, 360)` from [from] to [to].
double initialBearingDegrees(GeoCoord from, GeoCoord to) {
  final lat1 = _toRad(from.lat);
  final lat2 = _toRad(to.lat);
  final dLon = _toRad(to.lon - from.lon);
  final y = math.sin(dLon) * math.cos(lat2);
  final x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
  final deg = (math.atan2(y, x) * 180.0 / math.pi) % 360.0;
  return deg < 0 ? deg + 360.0 : deg;
}

/// Shortest signed angular difference in degrees `[-180, 180]` from [fromDeg] to [toDeg].
double shortestAngleDeltaDegrees(double fromDeg, double toDeg) {
  var diff = (toDeg - fromDeg) % 360.0;
  if (diff > 180.0) diff -= 360.0;
  if (diff < -180.0) diff += 360.0;
  return diff;
}

/// Builds cumulative Haversine distances in meters along [coords].
List<double> buildCumulativeDistancesM(List<GeoCoord> coords) {
  if (coords.isEmpty) return const <double>[];
  final cum = List<double>.filled(coords.length, 0.0);
  for (var i = 1; i < coords.length; i++) {
    cum[i] = cum[i - 1] + haversineDistanceM(coords[i - 1], coords[i]);
  }
  return cum;
}

/// Linearly interpolates a coordinate at [targetDistanceM] along a polyline.
GeoCoord? sampleCoordAtDistance(
  List<GeoCoord> coords,
  List<double> cumulativeDistancesM,
  double targetDistanceM,
) {
  final n = coords.length;
  if (n == 0 || cumulativeDistancesM.length != n) return null;
  if (n == 1 || targetDistanceM <= 0) return coords.first;
  final total = cumulativeDistancesM[n - 1];
  if (targetDistanceM >= total) return coords.last;

  var lo = 0;
  var hi = n - 1;
  while (lo + 1 < hi) {
    final mid = (lo + hi) >> 1;
    if (cumulativeDistancesM[mid] <= targetDistanceM) {
      lo = mid;
    } else {
      hi = mid;
    }
  }

  final d0 = cumulativeDistancesM[lo];
  final d1 = cumulativeDistancesM[hi];
  final span = d1 - d0;
  if (span <= 1e-6) return coords[lo];
  final t = (targetDistanceM - d0) / span;
  return GeoCoord(
    lon: coords[lo].lon + (coords[hi].lon - coords[lo].lon) * t,
    lat: coords[lo].lat + (coords[hi].lat - coords[lo].lat) * t,
  );
}

/// Projects [target] onto the nearest segment of [coords] and maps it into profile distance space.
double? findNearestDistanceOnRoute(
  List<GeoCoord> coords,
  List<double> cumulativeDistancesM,
  double totalProfileM,
  GeoCoord target,
) {
  final n = coords.length;
  if (n < 2 || cumulativeDistancesM.length != n || totalProfileM <= 0) {
    return null;
  }

  final totalCoordsM = cumulativeDistancesM[n - 1];
  if (totalCoordsM <= 0) return null;

  final cosLat = math.cos(_toRad(target.lat));
  final px = target.lon * cosLat;
  final py = target.lat;

  var bestDistSq = double.infinity;
  var bestCumM = 0.0;

  for (var i = 0; i < n - 1; i++) {
    final ax = coords[i].lon * cosLat;
    final ay = coords[i].lat;
    final bx = coords[i + 1].lon * cosLat;
    final by = coords[i + 1].lat;

    final abx = bx - ax;
    final aby = by - ay;
    final abLenSq = abx * abx + aby * aby;
    final t = abLenSq > 1e-18
        ? (((px - ax) * abx + (py - ay) * aby) / abLenSq).clamp(0.0, 1.0)
        : 0.0;

    final dx = px - (ax + t * abx);
    final dy = py - (ay + t * aby);
    final distSq = dx * dx + dy * dy;

    if (distSq < bestDistSq) {
      bestDistSq = distSq;
      final segLen = cumulativeDistancesM[i + 1] - cumulativeDistancesM[i];
      bestCumM = cumulativeDistancesM[i] + t * segLen;
    }
  }

  return (bestCumM / totalCoordsM) * totalProfileM;
}

/// Computes the tight bounding box covering [coords], or null if empty.
GeoBounds? computeGeoBounds(List<GeoCoord> coords) {
  if (coords.isEmpty) return null;
  var west = coords.first.lon;
  var east = west;
  var south = coords.first.lat;
  var north = south;
  for (var i = 1; i < coords.length; i++) {
    final pt = coords[i];
    if (pt.lon < west) west = pt.lon;
    if (pt.lon > east) east = pt.lon;
    if (pt.lat < south) south = pt.lat;
    if (pt.lat > north) north = pt.lat;
  }
  return GeoBounds(west: west, south: south, east: east, north: north);
}
