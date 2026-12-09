import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';
import 'map_search_pill.dart';

export 'map_search_pill.dart' show MapSearchPill;

/// Vertical stack of 56x56 dp glove-ready floating map controls (Layers, Compass, GPS).
class MapHudControls extends StatelessWidget {
  const MapHudControls({
    super.key,
    required this.trackingMode,
    required this.cameraBearing,
    required this.showVectorTrails,
    required this.trailsAvailable,
    required this.onOpenLayers,
    required this.onResetNorth,
    required this.onCycleTracking,
  });

  final CameraTrackingMode trackingMode;
  final double cameraBearing;
  final bool showVectorTrails;
  final bool trailsAvailable;
  final VoidCallback onOpenLayers;
  final VoidCallback onResetNorth;
  final VoidCallback onCycleTracking;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final gpsIcon = switch (trackingMode) {
      CameraTrackingMode.free => Icons.my_location_rounded,
      CameraTrackingMode.followGps => Icons.gps_fixed_rounded,
      CameraTrackingMode.followCompass => Icons.explore_rounded,
    };
    final gpsTooltip = switch (trackingMode) {
      CameraTrackingMode.free => 'Wyśrodkuj na GPS',
      CameraTrackingMode.followGps => 'Włącz tryb kompasu',
      CameraTrackingMode.followCompass => 'Zakończ śledzenie GPS',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MapHudButton(
          tooltip: 'Warstwy mapy',
          onPressed: onOpenLayers,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(Icons.layers_outlined, size: 24, color: tokens.ink),
              if (showVectorTrails && trailsAvailable)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: tokens.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.surface, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _MapHudButton(
          tooltip: 'Ustaw północ u góry',
          activeTone: cameraBearing.abs() > 2
              ? _HudButtonTone.softAccent
              : _HudButtonTone.neutral,
          onPressed: onResetNorth,
          child: Transform.rotate(
            angle: -cameraBearing * math.pi / 180,
            child: CustomPaint(
              size: const Size(24, 24),
              painter: _CompassNeedlePainter(
                northColor: tokens.accent,
                southColor: tokens.inkMuted,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _MapHudButton(
          tooltip: gpsTooltip,
          activeTone: switch (trackingMode) {
            CameraTrackingMode.free => _HudButtonTone.neutral,
            CameraTrackingMode.followGps => _HudButtonTone.softAccent,
            CameraTrackingMode.followCompass => _HudButtonTone.solidAccent,
          },
          onPressed: onCycleTracking,
          child: Icon(
            gpsIcon,
            size: 24,
            color: switch (trackingMode) {
              CameraTrackingMode.free => tokens.ink,
              CameraTrackingMode.followGps => tokens.accent,
              CameraTrackingMode.followCompass => tokens.onAccent,
            },
          ),
        ),
      ],
    );
  }
}

enum _HudButtonTone { neutral, softAccent, solidAccent }

class _MapHudButton extends StatelessWidget {
  const _MapHudButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.activeTone = _HudButtonTone.neutral,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final _HudButtonTone activeTone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bg = switch (activeTone) {
      _HudButtonTone.neutral => tokens.surface.withValues(
        alpha: disableAnimations ? 0.96 : 0.84,
      ),
      _HudButtonTone.softAccent => Color.alphaBlend(
        tokens.accentSoft,
        tokens.surface.withValues(alpha: disableAnimations ? 0.96 : 0.88),
      ),
      _HudButtonTone.solidAccent => tokens.accent,
    };
    final border = switch (activeTone) {
      _HudButtonTone.neutral => tokens.line,
      _HudButtonTone.softAccent => tokens.accent.withValues(alpha: 0.5),
      _HudButtonTone.solidAccent => tokens.accent,
    };

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: FrostedHudFrame(
          radius: RidgeTokens.radiusMd,
          fillColor: bg,
          borderColor: border,
          enableBlur: activeTone != _HudButtonTone.solidAccent,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompassNeedlePainter extends CustomPainter {
  const _CompassNeedlePainter({
    required this.northColor,
    required this.southColor,
  });

  final Color northColor;
  final Color southColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final halfW = size.width * 0.19;

    final northPath = Path()
      ..moveTo(cx, size.height * 0.1)
      ..lineTo(cx + halfW, cy)
      ..lineTo(cx, cy - size.height * 0.08)
      ..lineTo(cx - halfW, cy)
      ..close();

    final southPath = Path()
      ..moveTo(cx, size.height * 0.9)
      ..lineTo(cx + halfW, cy)
      ..lineTo(cx, cy + size.height * 0.08)
      ..lineTo(cx - halfW, cy)
      ..close();

    canvas.drawPath(northPath, Paint()..color = northColor);
    canvas.drawPath(southPath, Paint()..color = southColor);
  }

  @override
  bool shouldRepaint(_CompassNeedlePainter oldDelegate) {
    return oldDelegate.northColor != northColor ||
        oldDelegate.southColor != southColor;
  }
}
