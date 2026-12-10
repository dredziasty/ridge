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

    final maxLabelW = math.min(190.0, geometry.plotWidth * 0.48);
    final labelOrder = List<PlottedPoi>.of(plottedPois)
      ..sort((a, b) {
        final aSnap = scrubPreview?.snappedPoi?.id == a.poi.id ? 0 : 1;
        final bSnap = scrubPreview?.snappedPoi?.id == b.poi.id ? 0 : 1;
        if (aSnap != bSnap) return aSnap.compareTo(bSnap);
        return a.poi.priorityRank.compareTo(b.poi.priorityRank);
      });
    final placedSpans = <(double, double)>[];
    final placedLabels = <String, ({TextPainter tp, double lx})>{};

    for (final item in labelOrder) {
      final isSnapped = scrubPreview?.snappedPoi?.id == item.poi.id;
      final tp = _layoutPoiLabel(
        name: item.poi.name,
        elevationM: item.poi.elevationM,
        maxWidth: maxLabelW,
        textScaler: effectiveScaler,
        style: TextStyle(
          fontFamily: RidgeTokens.sansFamily,
          fontSize: 11,
          fontWeight: isSnapped ? FontWeight.w600 : FontWeight.w500,
          color: isSnapped ? tokens.ink : tokens.inkSecondary,
        ),
      );
      final lx = (item.x - tp.width / 2)
          .clamp(padLeft, math.max(padLeft, plotRight - tp.width))
          .toDouble();
      final rx = lx + tp.width;
      final collides = placedSpans.any((s) => lx < s.$2 + 8 && rx > s.$1 - 8);
      if (!collides) {
        placedSpans.add((lx, rx));
        placedLabels[item.poi.id] = (tp: tp, lx: lx);
      }
    }

    for (final item in plottedPois) {
      final iy = mapY(item.y);
      final color = poiToneColor(item.poi.kind, tokens);
      final shape = poiShapeForKind(item.poi.kind);
      final isSnapped = scrubPreview?.snappedPoi?.id == item.poi.id;
      final placed = placedLabels[item.poi.id];

      if (placed != null && iy > padTop + 4) {
        _drawDashed(
          canvas,
          Offset(item.x, padTop - 4),
          Offset(item.x, iy - 6),
          Paint()
            ..color = color.withValues(alpha: isSnapped ? 0.9 : 0.45)
            ..strokeWidth = 1.0,
          dash: 2,
          gap: 2,
        );
      }

      drawPoiMarker(
        canvas,
        item.x,
        iy,
        shape,
        Paint()..color = color,
        strokePaint,
      );

      if (placed != null) {
        placed.tp.paint(canvas, Offset(placed.lx, 4));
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

TextPainter _layoutPoiLabel({
  required String name,
  required int? elevationM,
  required double maxWidth,
  required TextScaler textScaler,
  required TextStyle style,
}) {
  final suffix = elevationM != null ? ' ${elevationM}m' : '';
  final candidates = <String>[
    '$name$suffix',
    if (name.length > 13) '${name.substring(0, 12)}…$suffix',
    if (name.length > 9) '${name.substring(0, 8)}…$suffix',
    if (name.length > 6) '${name.substring(0, 5)}…$suffix',
  ];
  TextPainter? last;
  for (final text in candidates) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    last = tp;
    if (tp.width <= maxWidth) return tp;
  }
  return last!..layout(maxWidth: maxWidth);
}
