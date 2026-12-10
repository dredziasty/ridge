import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

const double _thumbViewBox = 44.0;
final RegExp _svgCmdRe = RegExp(
  r'([ML])\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)',
);

/// Renders the server-generated `0..44 × 0..44` SVG `thumbnail_path` polyline
/// with start/end dots, matching `apps/web/src/features/routes/components/RouteThumbnail.svelte`.
class RouteThumbnail extends StatelessWidget {
  const RouteThumbnail({
    super.key,
    required this.thumbnailPath,
    this.size = 48,
    this.highlighted = false,
    this.routeColor,
  });

  final String? thumbnailPath;
  final double size;
  final bool highlighted;
  final Color? routeColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = routeColor != null
        ? RouteColors.adaptForChartSurface(routeColor!, isDark: isDark)
        : tokens.accent;
    final parsed = _parsePoints(thumbnailPath);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: highlighted
              ? activeColor.withValues(alpha: 0.12)
              : tokens.elevated,
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          border: Border.all(
            color: highlighted
                ? activeColor.withValues(alpha: 0.45)
                : tokens.lineSubtle,
          ),
        ),
        child: parsed.length >= 2
            ? CustomPaint(
                painter: _RouteThumbnailPainter(
                  points: parsed,
                  strokeColor: highlighted ? activeColor : tokens.inkSecondary,
                  startColor: tokens.success,
                  endColor: activeColor,
                ),
              )
            : Center(
                child: Icon(
                  Icons.route_rounded,
                  size: 20,
                  color: tokens.inkMuted,
                ),
              ),
      ),
    );
  }

  static List<Offset> _parsePoints(String? path) {
    if (path == null || path.isEmpty) return const <Offset>[];
    final points = <Offset>[];
    for (final match in _svgCmdRe.allMatches(path)) {
      final x = double.tryParse(match.group(2) ?? '');
      final y = double.tryParse(match.group(3) ?? '');
      if (x != null && y != null && x.isFinite && y.isFinite) {
        points.add(Offset(x, y));
      }
    }
    return points;
  }
}

class _RouteThumbnailPainter extends CustomPainter {
  const _RouteThumbnailPainter({
    required this.points,
    required this.strokeColor,
    required this.startColor,
    required this.endColor,
  });

  final List<Offset> points;
  final Color strokeColor;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _thumbViewBox;
    final sy = size.height / _thumbViewBox;
    final scale = math.min(sx, sy);

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = Offset(points[i].dx * sx, points[i].dy * sy);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }

    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    final start = points.first;
    final end = points.last;
    final loopDist = (end - start).distance;
    final isLoop = loopDist <= 2.5;

    canvas.drawCircle(
      Offset(start.dx * sx, start.dy * sy),
      (isLoop ? 2.6 : 2.1) * scale,
      Paint()..color = startColor,
    );
    if (!isLoop) {
      canvas.drawCircle(
        Offset(end.dx * sx, end.dy * sy),
        2.1 * scale,
        Paint()..color = endColor,
      );
    }
  }

  @override
  bool shouldRepaint(_RouteThumbnailPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor;
  }
}
