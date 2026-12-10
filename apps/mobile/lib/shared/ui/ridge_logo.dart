import 'package:material_ui/material_ui.dart';

import 'ridge_tokens.dart';

enum RidgeLogoVariant { tile, mark }

/// Pure vector Ridge monogram matching `apps/web/src/shared/ui/RidgeLogo.svelte`.
///
/// Mount `tile` directly on surfaces and `mark` directly on headers/controls;
/// never nest this emblem inside an accent-soft icon well.
class RidgeLogo extends StatelessWidget {
  const RidgeLogo({
    super.key,
    this.variant = RidgeLogoVariant.mark,
    this.size = 32,
    this.decorative = true,
    this.label = 'Ridge',
  });

  final RidgeLogoVariant variant;
  final double size;
  final bool decorative;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final width = variant == RidgeLogoVariant.tile
        ? size
        : size * (560.0 / 600.0);

    final inkColor = variant == RidgeLogoVariant.tile
        ? RidgePalette.darkInk
        : tokens.ink;
    final accentColor = variant == RidgeLogoVariant.tile
        ? RidgePalette.darkAccent
        : tokens.accent;

    final paint = SizedBox(
      width: width,
      height: size,
      child: CustomPaint(
        painter: _RidgeLogoPainter(
          variant: variant,
          inkColor: inkColor,
          accentColor: accentColor,
        ),
      ),
    );

    if (decorative) {
      return ExcludeSemantics(child: paint);
    }
    return Semantics(image: true, label: label, child: paint);
  }
}

/// Consistent AppBar title pairing the bare Ridge monogram with a section label.
/// Suppresses the monogram on expanded viewports (`>= 600 dp`) where `NavigationRail`
/// already displays the brand mark, avoiding duplicate side-by-side logos.
class RidgeAppBarTitle extends StatelessWidget {
  const RidgeAppBarTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final showMark = MediaQuery.sizeOf(context).width < 600;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          const RidgeLogo(variant: RidgeLogoVariant.mark, size: 20),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class _RidgeLogoPainter extends CustomPainter {
  const _RidgeLogoPainter({
    required this.variant,
    required this.inkColor,
    required this.accentColor,
  });

  final RidgeLogoVariant variant;
  final Color inkColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (variant == RidgeLogoVariant.tile) {
      _paintTile(canvas, size);
    } else {
      _paintMark(canvas, size);
    }
  }

  void _paintTile(Canvas canvas, Size size) {
    final s = size.width / 512.0;
    canvas.save();
    canvas.scale(s, s);

    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5, 5, 502, 502),
      const Radius.circular(107),
    );
    canvas.drawRRect(rect, Paint()..color = RidgePalette.darkCanvas);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = RidgePalette.darkHover
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );

    canvas.translate(-56.67, -55.47);
    canvas.scale(0.62293, 0.62293);
    _paintMonogramPaths(canvas);
    canvas.restore();
  }

  void _paintMark(Canvas canvas, Size size) {
    final sx = size.width / 560.0;
    final sy = size.height / 600.0;
    canvas.save();
    canvas.scale(sx, sy);
    canvas.translate(-228.5, -200.0);
    _paintMonogramPaths(canvas);
    canvas.restore();
  }

  void _paintMonogramPaths(Canvas canvas) {
    final inkPaint = Paint()..color = inkColor;
    final accentPaint = Paint()..color = accentColor;

    // Lower-left basalt stem fragment
    final stem = Path()
      ..moveTo(230, 752)
      ..lineTo(380, 602)
      ..lineTo(380, 800)
      ..lineTo(230, 800)
      ..close();
    canvas.drawPath(stem, inkPaint);

    // Upper R bowl carved by mountain ridge silhouette
    final upper = Path()
      ..moveTo(230, 200)
      ..lineTo(530, 200)
      ..cubicTo(601.5, 200, 663.9, 224.5, 702, 268)
      ..lineTo(577, 384)
      ..lineTo(499, 306)
      ..lineTo(407, 405)
      ..lineTo(379, 387)
      ..lineTo(230, 535)
      ..close();
    canvas.drawPath(upper, inkPaint);

    // Diagonal Alpine Trail Orange blaze and lower R leg
    final blaze = Path()
      ..moveTo(723, 297)
      ..cubicTo(765.5, 370.4, 770.6, 532, 619, 589)
      ..lineTo(787, 800)
      ..lineTo(622, 800)
      ..lineTo(476, 614)
      ..lineTo(516, 548)
      ..lineTo(578, 523)
      ..lineTo(654, 404)
      ..lineTo(552, 493)
      ..lineTo(482, 511)
      ..lineTo(230, 770)
      ..lineTo(230, 646)
      ..lineTo(430, 482)
      ..lineTo(536, 464)
      ..close();
    canvas.drawPath(blaze, accentPaint);
  }

  @override
  bool shouldRepaint(covariant _RidgeLogoPainter oldDelegate) {
    return oldDelegate.variant != variant ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.accentColor != accentColor;
  }
}
