import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Compact WGS-84 bounding box representing one corridor tile-pyramid region.
@immutable
class CorridorBox {
  const CorridorBox({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  factory CorridorBox.fromJson(Map<String, dynamic> json) => CorridorBox(
    west: (json['west'] as num).toDouble(),
    south: (json['south'] as num).toDouble(),
    east: (json['east'] as num).toDouble(),
    north: (json['north'] as num).toDouble(),
  );

  final double west;
  final double south;
  final double east;
  final double north;

  double get areaDegSq =>
      math.max(0.0, east - west) * math.max(0.0, north - south);

  double intersectionAreaDegSq(CorridorBox o) {
    final w = math.max(0.0, math.min(east, o.east) - math.max(west, o.west));
    final h = math.max(
      0.0,
      math.min(north, o.north) - math.max(south, o.south),
    );
    return w * h;
  }

  CorridorBox merge(CorridorBox o) => CorridorBox(
    west: math.min(west, o.west),
    south: math.min(south, o.south),
    east: math.max(east, o.east),
    north: math.max(north, o.north),
  );

  Map<String, double> toJson() => {
    'west': west,
    'south': south,
    'east': east,
    'north': north,
  };

  @override
  bool operator ==(Object other) =>
      other is CorridorBox &&
      other.west == west &&
      other.south == south &&
      other.east == east &&
      other.north == north;

  @override
  int get hashCode => Object.hash(west, south, east, north);
}

/// Deterministic corridor tile-count and storage estimate shown before download confirmation.
@immutable
class CorridorEstimate {
  const CorridorEstimate({
    required this.boxes,
    required this.minZoom,
    required this.rasterMaxZoom,
    required this.trailsMaxZoom,
    required this.includeVectorTrails,
    required this.rasterTileCount,
    required this.vectorTrailTileCount,
    required this.estimatedBytes,
    required this.naiveBboxTileCount,
  });

  final List<CorridorBox> boxes;
  final int minZoom;
  final int rasterMaxZoom;
  final int trailsMaxZoom;
  final bool includeVectorTrails;
  final int rasterTileCount;
  final int vectorTrailTileCount;
  final int estimatedBytes;
  final int naiveBboxTileCount;

  int get totalTileCount => rasterTileCount + vectorTrailTileCount;
  double get estimatedMb => estimatedBytes / (1024 * 1024);

  /// Fraction of tiles saved compared to downloading the single full route bounding box (`0..1`).
  double get savingsRatio => naiveBboxTileCount <= 0
      ? 0.0
      : ((naiveBboxTileCount - totalTileCount) / naiveBboxTileCount).clamp(
          0.0,
          1.0,
        );

  int get savingsPercent => (savingsRatio * 100).round();
}

String encodeCorridorBoxesJson(List<CorridorBox> boxes) =>
    jsonEncode([for (final b in boxes) b.toJson()]);

List<CorridorBox> decodeCorridorBoxesJson(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(CorridorBox.fromJson)
          .toList();
    }
  } catch (_) {}
  return const <CorridorBox>[];
}
