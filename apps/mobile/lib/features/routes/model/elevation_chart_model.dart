import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../map/model/map_models.dart';

/// Elevation chart layout constants matching web `chartModel.ts` tuned for mobile legibility.
abstract final class ElevationChartMetrics {
  static const double chartHeight = 168.0;
  static const double padLeft = 44.0;
  static const double padRight = 14.0;
  static const double padTop = 28.0;
  static const double padBottom = 24.0;
  static const double plotHeight = chartHeight - padTop - padBottom;
}

@immutable
class ChartPoint {
  const ChartPoint(this.x, this.y);

  final double x;
  final double y;
}

@immutable
class ChartYTick {
  const ChartYTick({required this.y, required this.label});

  final double y;
  final String label;
}

@immutable
class ChartXTick {
  const ChartXTick({required this.x, required this.label, required this.align});

  final double x;
  final String label;

  /// -1 = left/start, 0 = center, 1 = right/end.
  final int align;
}

@immutable
class ElevationChartGeometry {
  const ElevationChartGeometry({
    required this.totalDistM,
    required this.yMin,
    required this.ySpan,
    required this.plotWidth,
    required this.points,
    required this.yTicks,
    required this.xTicks,
  });

  final double totalDistM;
  final double yMin;
  final double ySpan;
  final double plotWidth;
  final List<ChartPoint> points;
  final List<ChartYTick> yTicks;
  final List<ChartXTick> xTicks;

  double xForDistance(double distanceM) {
    final frac = (distanceM / totalDistM).clamp(0.0, 1.0);
    return ElevationChartMetrics.padLeft + frac * plotWidth;
  }

  double yForElevation(double elevationM) {
    final frac = (elevationM - yMin) / ySpan;
    return ElevationChartMetrics.padTop +
        (1.0 - frac) * ElevationChartMetrics.plotHeight;
  }

  double distanceForX(double localX) {
    final frac = ((localX - ElevationChartMetrics.padLeft) / plotWidth).clamp(
      0.0,
      1.0,
    );
    return frac * totalDistM;
  }
}

@immutable
class PlottedPoi {
  const PlottedPoi({
    required this.poi,
    required this.profileDistM,
    required this.x,
    required this.y,
    required this.showLabel,
    required this.shortLabel,
  });

  final RouteProfilePlace poi;
  final double profileDistM;
  final double x;
  final double y;
  final bool showLabel;
  final String shortLabel;
}

/// Computes downsampled polyline coordinates and axis ticks for the elevation chart.
ElevationChartGeometry? buildElevationChartGeometry(
  List<ElevationSample>? profile,
  double totalWidth,
) {
  if (profile == null || profile.length < 2) return null;
  final plotW = math.max(
    80.0,
    totalWidth - ElevationChartMetrics.padLeft - ElevationChartMetrics.padRight,
  );
  final totalDistM = math.max(1.0, profile.last.distanceM);

  var minE = profile.first.elevationM;
  var maxE = profile.first.elevationM;
  for (var i = 1; i < profile.length; i++) {
    final e = profile[i].elevationM;
    if (e < minE) minE = e;
    if (e > maxE) maxE = e;
  }

  final rawSpan = math.max(20.0, maxE - minE);
  final padE = rawSpan * 0.1;
  final yMin = ((minE - padE) / 10.0).floor() * 10.0;
  final yMax = ((maxE + padE) / 10.0).ceil() * 10.0;
  final ySpan = math.max(20.0, yMax - yMin);

  const maxPts = 240;
  final points = <ChartPoint>[];
  if (profile.length <= maxPts) {
    for (final s in profile) {
      final x =
          ElevationChartMetrics.padLeft + (s.distanceM / totalDistM) * plotW;
      final y =
          ElevationChartMetrics.padTop +
          (1.0 - (s.elevationM - yMin) / ySpan) *
              ElevationChartMetrics.plotHeight;
      points.add(ChartPoint(x, y));
    }
  } else {
    final step = (profile.length - 1) / (maxPts - 1);
    for (var i = 0; i < maxPts; i++) {
      final idx = math.min(profile.length - 1, (i * step).round());
      final s = profile[idx];
      final x =
          ElevationChartMetrics.padLeft + (s.distanceM / totalDistM) * plotW;
      final y =
          ElevationChartMetrics.padTop +
          (1.0 - (s.elevationM - yMin) / ySpan) *
              ElevationChartMetrics.plotHeight;
      points.add(ChartPoint(x, y));
    }
  }

  final yTicks = [0.0, 0.5, 1.0]
      .map((frac) {
        final val = yMin + frac * ySpan;
        final y =
            ElevationChartMetrics.padTop +
            (1.0 - frac) * ElevationChartMetrics.plotHeight;
        return ChartYTick(y: y, label: '${val.round()}');
      })
      .toList(growable: false);

  final xTickCount = plotW < 260 ? 3 : (plotW < 480 ? 4 : 6);
  final xTicks = List<ChartXTick>.generate(xTickCount, (i) {
    final frac = i / (xTickCount - 1);
    final km = (totalDistM * frac) / 1000.0;
    final x = ElevationChartMetrics.padLeft + frac * plotW;
    final label = totalDistM < 5000
        ? '${km.toStringAsFixed(1)} km'
        : '${km.round()} km';
    final align = i == 0 ? -1 : (i == xTickCount - 1 ? 1 : 0);
    return ChartXTick(x: x, label: label, align: align);
  }, growable: false);

  return ElevationChartGeometry(
    totalDistM: totalDistM,
    yMin: yMin,
    ySpan: ySpan,
    plotWidth: plotW,
    points: points,
    yTicks: yTicks,
    xTicks: xTicks,
  );
}

/// Projects along-route POIs onto the chart with priority-ordered non-overlapping labels.
List<PlottedPoi> buildPlottedPois({
  required ElevationChartGeometry? geometry,
  required List<ElevationSample>? profile,
  required List<RouteProfilePlace> pois,
  required double totalCoordsM,
}) {
  if (geometry == null ||
      profile == null ||
      profile.length < 2 ||
      pois.isEmpty) {
    return const <PlottedPoi>[];
  }

  final scale = totalCoordsM > 0 ? geometry.totalDistM / totalCoordsM : 1.0;
  final raw = <({RouteProfilePlace poi, double distM, double x, double y})>[];
  for (final poi in pois) {
    final profileDistM = (poi.routeDistanceM * scale).clamp(
      0.0,
      geometry.totalDistM,
    );
    final elevM = sampleElevationAtDistance(profile, profileDistM);
    raw.add((
      poi: poi,
      distM: profileDistM,
      x: geometry.xForDistance(profileDistM),
      y: geometry.yForElevation(elevM),
    ));
  }

  final maxLabels = geometry.plotWidth < 300
      ? 2
      : (geometry.plotWidth < 480 ? 3 : 5);
  const minGapPx = 92.0;
  final sortedIndices = List<int>.generate(
    raw.length,
    (i) => i,
  )..sort((a, b) => raw[a].poi.priorityRank.compareTo(raw[b].poi.priorityRank));

  final showLabelIdx = <int>{};
  final placedXs = <double>[];
  for (final idx in sortedIndices) {
    if (placedXs.length >= maxLabels) break;
    final x = raw[idx].x;
    if (x < ElevationChartMetrics.padLeft + 34 ||
        x > ElevationChartMetrics.padLeft + geometry.plotWidth - 34) {
      continue;
    }
    if (placedXs.every((px) => (px - x).abs() >= minGapPx)) {
      showLabelIdx.add(idx);
      placedXs.add(x);
    }
  }

  return List<PlottedPoi>.generate(raw.length, (i) {
    final item = raw[i];
    final name = item.poi.name.length > 14
        ? '${item.poi.name.substring(0, 13)}…'
        : item.poi.name;
    final shortLabel = item.poi.elevationM != null
        ? '$name ${item.poi.elevationM}m'
        : name;
    return PlottedPoi(
      poi: item.poi,
      profileDistM: item.distM,
      x: item.x,
      y: item.y,
      showLabel: showLabelIdx.contains(i),
      shortLabel: shortLabel,
    );
  }, growable: false);
}

/// Finds the closest plotted POI within [thresholdPx] of [scrubX] (or directly selected [activePoiId]).
PlottedPoi? findNearestPlottedPoi(
  List<PlottedPoi> plottedPois, {
  String? activePoiId,
  double? scrubX,
  double thresholdPx = 16.0,
}) {
  if (plottedPois.isEmpty) return null;
  if (activePoiId != null) {
    for (final item in plottedPois) {
      if (item.poi.id == activePoiId) return item;
    }
  }
  if (scrubX == null) return null;
  PlottedPoi? nearest;
  var bestPx = thresholdPx;
  for (final item in plottedPois) {
    final dx = (item.x - scrubX).abs();
    if (dx < bestPx) {
      bestPx = dx;
      nearest = item;
    }
  }
  return nearest;
}
