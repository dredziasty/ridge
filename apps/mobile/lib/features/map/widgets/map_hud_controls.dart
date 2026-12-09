import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

BoxShadow _floatingHudShadow(Brightness brightness) {
  final alpha = brightness == Brightness.dark ? 0.42 : 0.16;
  return BoxShadow(
    color: Colors.black.withValues(alpha: alpha),
    blurRadius: 16,
    offset: const Offset(0, 6),
  );
}

/// Floating search trigger pill anchored at the top safe area over the map canvas.
class MapSearchPill extends StatelessWidget {
  const MapSearchPill({
    super.key,
    required this.selectedPlace,
    required this.onTapSearch,
    required this.onClearPlace,
  });

  final PlaceResult? selectedPlace;
  final VoidCallback onTapSearch;
  final VoidCallback onClearPlace;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final brightness = Theme.of(context).brightness;
    final textTheme = Theme.of(context).textTheme;
    final place = selectedPlace;

    return Semantics(
      button: true,
      label: 'Szukaj szczytu, schroniska lub miejsca na mapie',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
          border: Border.all(color: tokens.line),
          boxShadow: [_floatingHudShadow(brightness)],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTapSearch,
            borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.only(left: 16, right: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: place != null ? tokens.accent : tokens.inkMuted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: place == null
                          ? Text(
                              'Szukaj szczytu, schroniska...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  place.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleSmall,
                                ),
                                Text(
                                  place.elevationM != null
                                      ? '${place.polishKindLabel} · ${place.elevationM} m n.p.m.'
                                      : place.polishKindLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.telemetryStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: tokens.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    if (place != null)
                      IconButton(
                        onPressed: onClearPlace,
                        tooltip: 'Wyczyść wybrane miejsce',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: tokens.inkSecondary,
                        ),
                      )
                    else
                      const SizedBox(width: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
    final brightness = Theme.of(context).brightness;
    final bg = switch (activeTone) {
      _HudButtonTone.neutral => tokens.surface.withValues(alpha: 0.94),
      _HudButtonTone.softAccent => Color.alphaBlend(
        tokens.accentSoft,
        tokens.surface.withValues(alpha: 0.96),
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
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
            border: Border.all(color: border),
            boxShadow: [_floatingHudShadow(brightness)],
          ),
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
