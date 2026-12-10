import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../../map/widgets/map_search_pill.dart';

/// 56x56 dp glove-ready frosted map trigger button to enter online route planning mode.
class PlannerStartButton extends StatelessWidget {
  const PlannerStartButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: 'Zaplanuj trasę',
      child: Semantics(
        button: true,
        label: 'Zaplanuj trasę',
        child: FrostedHudFrame(
          radius: RidgeTokens.radiusMd,
          fillColor: tokens.surface.withValues(
            alpha: disableAnimations ? 0.96 : 0.84,
          ),
          borderColor: tokens.line,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Center(
                  child: Icon(
                    Icons.alt_route_rounded,
                    size: 24,
                    color: tokens.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact `CustomPainter` rendering the live planned elevation profile preview.
class MiniElevationPainter extends CustomPainter {
  const MiniElevationPainter({
    required this.profile,
    required this.lineColor,
    required this.fillColor,
    required this.gridColor,
  });

  final List<ElevationSample> profile;
  final Color lineColor;
  final Color fillColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (profile.length < 2 || size.width <= 0 || size.height <= 0) return;

    var minE = profile.first.elevationM;
    var maxE = profile.first.elevationM;
    for (final s in profile) {
      if (s.elevationM < minE) minE = s.elevationM;
      if (s.elevationM > maxE) maxE = s.elevationM;
    }
    final maxD = math.max(1.0, profile.last.distanceM);
    final spanE = math.max(20.0, maxE - minE);
    const topPad = 6.0;
    const bottomPad = 6.0;
    final drawH = size.height - topPad - bottomPad;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - bottomPad),
      Offset(size.width, size.height - bottomPad),
      gridPaint,
    );

    final linePath = Path();
    final fillPath = Path();

    for (var i = 0; i < profile.length; i++) {
      final x = (profile[i].distanceM / maxD) * size.width;
      final normY = (profile[i].elevationM - minE) / spanE;
      final y = topPad + drawH * (1 - normY);
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height - bottomPad);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height - bottomPad);
    fillPath.close();

    canvas.drawPath(fillPath, Paint()..color = fillColor);
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(MiniElevationPainter oldDelegate) {
    return oldDelegate.profile != profile ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.fillColor != fillColor;
  }
}
