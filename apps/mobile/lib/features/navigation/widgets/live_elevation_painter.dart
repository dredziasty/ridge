import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../routes/model/elevation_chart_model.dart';
import '../../routes/widgets/elevation_profile_painter.dart';
import '../model/navigation_models.dart';

/// CustomPainter for active navigation elevation profile showing completed vs remaining
/// trail progress, live GPS marker, split-scrubbing span band, and along-route POIs.
class LiveElevationPainter extends CustomPainter {
  const LiveElevationPainter({
    required this.geometry,
    required this.plottedPois,
    required this.liveProfileDistM,
    required this.liveElevationM,
    required this.scrubPreview,
    required this.tokens,
    this.textScaler = TextScaler.noScaling,
  });

  final ElevationChartGeometry geometry;
  final List<PlottedPoi> plottedPois;
  final double liveProfileDistM;
  final double liveElevationM;
  final ScrubPreview? scrubPreview;
  final RidgeTokens tokens;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    const padLeft = ElevationChartMetrics.padLeft;
    const padTop = ElevationChartMetrics.padTop;
    final plotH = size.height - padTop - ElevationChartMetrics.padBottom;
    if (plotH <= 20) return;

    final plotRight = padLeft + geometry.plotWidth;
    final baselineY = padTop + plotH;
    final yScale = plotH / ElevationChartMetrics.plotHeight;
    double mapY(double origY) => padTop + (origY - padTop) * yScale;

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
      maxScaleFactor: 1.3,
    );

    for (final tick in geometry.yTicks) {
      final ty = mapY(tick.y);
      _drawDashed(
        canvas,
        Offset(padLeft, ty),
        Offset(plotRight, ty),
        gridPaint,
      );
      final tp = TextPainter(
        text: TextSpan(text: tick.label, style: tickStyle),
        textDirection: TextDirection.ltr,
        textScaler: effectiveScaler,
      )..layout();
      final yDx = (padLeft - tp.width - 6).clamp(0.0, padLeft);
      tp.paint(canvas, Offset(yDx, ty - tp.height / 2));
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

    final liveX = geometry.xForDistance(liveProfileDistM);
    final liveY = mapY(geometry.yForElevation(liveElevationM));

    // Highlight split-scrubbing span between live GPS position and scrubbed point.
    if (scrubPreview != null) {
      final scrubX = geometry.xForDistance(scrubPreview!.targetDistanceM);
      final left = math.min(liveX, scrubX);
      final right = math.max(liveX, scrubX);
      if (right - left >= 1.0) {
        canvas.drawRect(
          Rect.fromLTRB(left, padTop, right, baselineY),
          Paint()
            ..color =
                (scrubPreview!.isAhead ? tokens.accent : tokens.inkSecondary)
                    .withValues(alpha: 0.14),
        );
      }
    }

    if (geometry.points.length >= 2) {
      final fullLine = Path()
        ..moveTo(geometry.points.first.x, mapY(geometry.points.first.y));
      for (var i = 1; i < geometry.points.length; i++) {
        fullLine.lineTo(geometry.points[i].x, mapY(geometry.points[i].y));
      }

      final fullArea = Path.from(fullLine)
        ..lineTo(geometry.points.last.x, baselineY)
        ..lineTo(geometry.points.first.x, baselineY)
        ..close();

      // Completed segment (left of liveX) rendered subtly muted.
      if (liveX > padLeft + 1) {
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(padLeft, padTop - 4, liveX, baselineY));
        canvas.drawPath(
          fullArea,
          Paint()..color = tokens.inkMuted.withValues(alpha: 0.10),
        );
        canvas.drawPath(
          fullLine,
          Paint()
            ..color = tokens.inkMuted
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        canvas.restore();
      }

      // Remaining segment (right of liveX) rendered in crisp trail-blaze accent.
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(liveX, padTop - 4, plotRight + 2, baselineY),
      );
      canvas.drawPath(
        fullArea,
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  tokens.accent.withValues(alpha: 0.28),
                  tokens.accent.withValues(alpha: 0.02),
                ],
              ).createShader(
                Rect.fromLTWH(padLeft, padTop, geometry.plotWidth, plotH),
              ),
      );
      canvas.drawPath(
        fullLine,
        Paint()
          ..color = tokens.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }

    final strokePaint = Paint()
      ..color = tokens.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final item in plottedPois) {
      final iy = mapY(item.y);
      final color = poiToneColor(item.poi.kind, tokens);
      final shape = poiShapeForKind(item.poi.kind);
      final isSnapped = scrubPreview?.snappedPoi?.id == item.poi.id;

      drawPoiMarker(
        canvas,
        item.x,
        iy,
        shape,
        Paint()..color = color,
        strokePaint,
      );

      if (item.showLabel) {
        final labelTp = TextPainter(
          text: TextSpan(
            text: item.shortLabel,
            style: TextStyle(
              fontFamily: RidgeTokens.sansFamily,
              fontSize: 11,
              fontWeight: isSnapped ? FontWeight.w600 : FontWeight.w500,
              color: isSnapped ? tokens.ink : tokens.inkSecondary,
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: effectiveScaler,
          maxLines: 1,
        )..layout(maxWidth: 128);
        final lx = (item.x - labelTp.width / 2).clamp(
          padLeft,
          plotRight - labelTp.width,
        );
        labelTp.paint(canvas, Offset(lx, 4));
      }
    }

    // Live hiker GPS marker on the elevation profile.
    _drawDashed(
      canvas,
      Offset(liveX, padTop),
      Offset(liveX, baselineY),
      Paint()
        ..color = tokens.accent.withValues(alpha: 0.55)
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      Offset(liveX, liveY),
      5.5,
      Paint()..color = tokens.accent,
    );
    canvas.drawCircle(
      Offset(liveX, liveY),
      5.5,
      Paint()
        ..color = tokens.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Split-scrubbing crosshair & target marker.
    if (scrubPreview != null) {
      final sx = geometry.xForDistance(scrubPreview!.targetDistanceM);
      final sy = mapY(geometry.yForElevation(scrubPreview!.targetElevationM));
      _drawDashed(
        canvas,
        Offset(sx, padTop),
        Offset(sx, baselineY),
        Paint()
          ..color = tokens.inkSecondary
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(Offset(sx, sy), 5.0, Paint()..color = tokens.info);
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
  bool shouldRepaint(LiveElevationPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.plottedPois != plottedPois ||
      oldDelegate.liveProfileDistM != liveProfileDistM ||
      oldDelegate.liveElevationM != liveElevationM ||
      oldDelegate.scrubPreview != scrubPreview ||
      oldDelegate.tokens != tokens ||
      oldDelegate.textScaler != textScaler;
}

void _drawDashed(
  Canvas canvas,
  Offset start,
  Offset end,
  Paint paint, {
  double dash = 3,
  double gap = 2.5,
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
