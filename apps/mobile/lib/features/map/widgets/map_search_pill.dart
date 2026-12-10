import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

/// Shared frosted-glass frame used by floating map HUD controls and pills.
class FrostedHudFrame extends StatelessWidget {
  const FrostedHudFrame({
    super.key,
    required this.radius,
    required this.fillColor,
    required this.borderColor,
    required this.child,
    this.enableBlur = true,
    this.blurSigma = 12,
    this.elevatedShadow = true,
  });

  final double radius;
  final Color fillColor;
  final Color borderColor;
  final Widget child;
  final bool enableBlur;
  final double blurSigma;
  final bool elevatedShadow;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final br = BorderRadius.circular(radius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: br,
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
    final clipped = ClipRRect(
      borderRadius: br,
      child: enableBlur && !disableAnimations
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: surface,
            )
          : surface,
    );
    if (!elevatedShadow) return clipped;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: brightness == Brightness.dark ? 0.20 : 0.09,
            ),
            blurRadius: 6,
            offset: const Offset(0, 2),
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: clipped,
    );
  }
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
    final textTheme = Theme.of(context).textTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final place = selectedPlace;

    return Semantics(
      button: true,
      label: 'Szukaj szczytu, schroniska lub miejsca na mapie',
      child: FrostedHudFrame(
        radius: RidgeTokens.radiusLg,
        fillColor: tokens.surface.withValues(
          alpha: disableAnimations ? 0.96 : 0.84,
        ),
        borderColor: tokens.line,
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

/// Floating frosted pill displaying the currently overlaid saved route on `MapScreen`.
class ActiveRouteOverlayPill extends StatelessWidget {
  const ActiveRouteOverlayPill({
    super.key,
    required this.overlay,
    required this.onOpenDetail,
    required this.onClear,
  });

  final MapRouteOverlay overlay;
  final VoidCallback onOpenDetail;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return FrostedHudFrame(
      radius: RidgeTokens.radiusMd,
      fillColor: tokens.surface.withValues(
        alpha: disableAnimations ? 0.96 : 0.86,
      ),
      borderColor: tokens.accent.withValues(alpha: 0.45),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpenDetail,
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 4),
              child: Row(
                children: [
                  Icon(Icons.route_rounded, size: 18, color: tokens.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          overlay.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                        Text(
                          '${overlay.distanceKm.toStringAsFixed(2)} km',
                          style: tokens.telemetryStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ukryj trasę z mapy',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: onClear,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
