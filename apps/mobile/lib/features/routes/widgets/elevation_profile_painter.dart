import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../model/elevation_chart_model.dart';

/// Semantic marker shape for along-route POIs on the elevation chart and legend.
enum PoiMarkerShape { peak, saddle, hut }

PoiMarkerShape poiShapeForKind(String kind) {
  return switch (kind) {
    'hut' => PoiMarkerShape.hut,
    'saddle' => PoiMarkerShape.saddle,
    _ => PoiMarkerShape.peak,
  };
}

Color poiToneColor(String kind, RidgeTokens tokens) {
  return switch (kind) {
    'hut' => tokens.info,
    'saddle' => tokens.success,
    _ => tokens.warning,
  };
}

/// CustomPainter rendering the elevation curve, gridlines, POI pins, and scrub crosshair.
class ElevationProfilePainter extends CustomPainter {
  const ElevationProfilePainter({
    required this.geometry,
    required this.plottedPois,
    required this.scrubPoint,
    required this.activePoiId,
    required this.tokens,
    this.routeColor,
    this.textScaler = TextScaler.noScaling,
  });

  final ElevationChartGeometry geometry;
  final List<PlottedPoi> plottedPois;
  final RouteHoverPoint? scrubPoint;
  final String? activePoiId;
  final RidgeTokens tokens;
  final Color? routeColor;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    const padLeft = ElevationChartMetrics.padLeft;
    const padTop = ElevationChartMetrics.padTop;
    const plotH = ElevationChartMetrics.plotHeight;
    final plotRight = padLeft + geometry.plotWidth;
    const baselineY = padTop + plotH;
    final activeColor = routeColor ?? tokens.accent;

    final gridPaint = Paint()
      ..color = tokens.lineSubtle
      ..strokeWidth = 1.0;

    final tickStyle = tokens.telemetryStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: tokens.inkMuted,
    );
    final effectiveScaler = textScaler.clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.35,
    );

    for (final tick in geometry.yTicks) {
      drawDashedLine(
        canvas,
        Offset(padLeft, tick.y),
        Offset(plotRight, tick.y),
        gridPaint,
      );
      final tp = TextPainter(
        text: TextSpan(text: tick.label, style: tickStyle),
        textDirection: TextDirection.ltr,
        textScaler: effectiveScaler,
      )..layout();
      final yDx = (padLeft - tp.width - 6).clamp(0.0, padLeft);
      tp.paint(canvas, Offset(yDx, tick.y - tp.height / 2));
    }

    for (final tick in geometry.xTicks) {
      final tp = TextPainter(
        text: TextSpan(text: tick.label, style: tickStyle),
        textDirection: TextDirection.ltr,
        textScaler: effectiveScaler,
      )..layout();
      final dx = switch (tick.align) {
        -1 => tick.x,
        1 => tick.x - tp.width,
        _ => tick.x - tp.width / 2,
      };
      tp.paint(canvas, Offset(dx, size.height - tp.height - 2));
    }

    if (geometry.points.length >= 2) {
      final linePath = Path()
        ..moveTo(geometry.points.first.x, geometry.points.first.y);
      for (var i = 1; i < geometry.points.length; i++) {
        linePath.lineTo(geometry.points[i].x, geometry.points[i].y);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(geometry.points.last.x, baselineY)
        ..lineTo(geometry.points.first.x, baselineY)
        ..close();

      final areaPaint = Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                activeColor.withValues(alpha: 0.26),
                activeColor.withValues(alpha: 0.02),
              ],
            ).createShader(
              Rect.fromLTWH(padLeft, padTop, geometry.plotWidth, plotH),
            );
      canvas.drawPath(areaPath, areaPaint);

      final linePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, linePaint);
    }

    final strokePaint = Paint()
      ..color = tokens.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final item in plottedPois) {
      final isHighlighted = activePoiId == item.poi.id;
      final color = poiToneColor(item.poi.kind, tokens);
      final shape = poiShapeForKind(item.poi.kind);

      if (item.showLabel) {
        final stemPaint = Paint()
          ..color = color.withValues(alpha: isHighlighted ? 0.9 : 0.45)
          ..strokeWidth = 1.0;
        drawDashedLine(
          canvas,
          Offset(item.x, padTop - 4),
          Offset(item.x, item.y - 6),
          stemPaint,
          dash: 2,
          gap: 2,
        );
      }

      final fillPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      drawPoiMarker(canvas, item.x, item.y, shape, fillPaint, strokePaint);

      if (item.showLabel) {
        final labelTp = TextPainter(
          text: TextSpan(
            text: item.shortLabel,
            style: TextStyle(
              fontFamily: RidgeTokens.sansFamily,
              fontSize: 11,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? tokens.ink : tokens.inkSecondary,
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: effectiveScaler,
          maxLines: 1,
        )..layout(maxWidth: 136);
        final lx = (item.x - labelTp.width / 2).clamp(
          padLeft,
          plotRight - labelTp.width,
        );
        labelTp.paint(canvas, Offset(lx, 4));
      }
    }

    if (scrubPoint != null) {
      final sx = geometry.xForDistance(scrubPoint!.distanceM);
      final sy = geometry.yForElevation(scrubPoint!.elevationM);
      final crosshairPaint = Paint()
        ..color = tokens.inkSecondary
        ..strokeWidth = 1.0;
      drawDashedLine(
        canvas,
        Offset(sx, padTop),
        Offset(sx, baselineY),
        crosshairPaint,
        dash: 3,
        gap: 2,
      );
      canvas.drawCircle(Offset(sx, sy), 5.0, Paint()..color = activeColor);
      canvas.drawCircle(
        Offset(sx, sy),
        5.0,
        Paint()
          ..color = tokens.surface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(ElevationProfilePainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.plottedPois != plottedPois ||
      oldDelegate.scrubPoint != scrubPoint ||
      oldDelegate.activePoiId != activePoiId ||
      oldDelegate.tokens != tokens ||
      oldDelegate.routeColor != routeColor ||
      oldDelegate.textScaler != textScaler;
}

/// Small legend swatch painter matching the elevation chart markers.
class PoiLegendMarkerPainter extends CustomPainter {
  const PoiLegendMarkerPainter({required this.shape, required this.color});

  final PoiMarkerShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    drawPoiMarker(canvas, size.width / 2, size.height / 2, shape, paint, null);
  }

  @override
  bool shouldRepaint(PoiLegendMarkerPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}

void drawPoiMarker(
  Canvas canvas,
  double cx,
  double cy,
  PoiMarkerShape shape,
  Paint fill,
  Paint? stroke,
) {
  switch (shape) {
    case PoiMarkerShape.peak:
      final path = Path()
        ..moveTo(cx, cy - 5.5)
        ..lineTo(cx - 4.8, cy + 3.5)
        ..lineTo(cx + 4.8, cy + 3.5)
        ..close();
      canvas.drawPath(path, fill);
      if (stroke != null) canvas.drawPath(path, stroke);
    case PoiMarkerShape.hut:
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: 8.5, height: 8.5),
        const Radius.circular(1.8),
      );
      canvas.drawRRect(rect, fill);
      if (stroke != null) canvas.drawRRect(rect, stroke);
    case PoiMarkerShape.saddle:
      final path = Path()
        ..moveTo(cx, cy - 5.0)
        ..lineTo(cx + 4.8, cy)
        ..lineTo(cx, cy + 5.0)
        ..lineTo(cx - 4.8, cy)
        ..close();
      canvas.drawPath(path, fill);
      if (stroke != null) canvas.drawPath(path, stroke);
  }
}

void drawDashedLine(
  Canvas canvas,
  Offset start,
  Offset end,
  Paint paint, {
  double dash = 3,
  double gap = 3,
}) {
  final total = (end - start).distance;
  if (total <= 0) return;
  final dir = (end - start) / total;
  var dist = 0.0;
  while (dist < total) {
    final segEnd = (dist + dash).clamp(0.0, total);
    canvas.drawLine(start + dir * dist, start + dir * segEnd, paint);
    dist += dash + gap;
  }
}
