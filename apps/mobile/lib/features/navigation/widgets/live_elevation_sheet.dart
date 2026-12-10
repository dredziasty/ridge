import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../../map/model/map_models.dart';
import '../../routes/model/elevation_chart_model.dart';
import '../model/navigation_models.dart';
import 'live_elevation_header.dart';
import 'live_elevation_painter.dart';

/// Collapsible bottom sheet docked over `MapScreen` during active navigation,
/// supporting Live Split-Scrubbing from the hiker's live GPS position to any point ahead.
class LiveElevationSheet extends StatelessWidget {
  const LiveElevationSheet({
    super.key,
    required this.routeName,
    required this.profile,
    required this.places,
    required this.totalCoordsDistanceM,
    required this.progress,
    required this.scrubPreview,
    required this.isExpanded,
    required this.onToggleExpanded,
    required this.onScrubChanged,
    this.routeColor,
  });

  final String routeName;
  final List<ElevationSample>? profile;
  final List<RouteProfilePlace> places;
  final double totalCoordsDistanceM;
  final NavProgress progress;
  final ScrubPreview? scrubPreview;
  final bool isExpanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<double?> onScrubChanged;
  final Color? routeColor;

  bool get _hasProfile => profile != null && profile!.length >= 2;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor = routeColor != null
        ? RouteColors.adaptForChartSurface(routeColor!, isDark: isDark)
        : tokens.accent;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(RidgeTokens.radiusLg),
        ),
        border: Border(top: BorderSide(color: tokens.line)),
      ),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _hasProfile ? onToggleExpanded : null,
              onVerticalDragEnd: _hasProfile
                  ? (details) {
                      final vy = details.primaryVelocity ?? 0;
                      if (vy < -180 && !isExpanded) {
                        onToggleExpanded();
                      } else if (vy > 180 && isExpanded) {
                        onToggleExpanded();
                      }
                    }
                  : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_hasProfile)
                      Container(
                        width: 32,
                        height: 3,
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: tokens.lineStrong,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 10, bottom: 8),
                      child: _ProgressHairline(
                        fraction: progress.progressFraction,
                        color: effectiveColor,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: LiveElevationHeader(
                            routeName: routeName,
                            progress: progress,
                            scrubPreview: scrubPreview,
                          ),
                        ),
                        if (_hasProfile)
                          IconButton(
                            onPressed: onToggleExpanded,
                            tooltip: isExpanded
                                ? 'Zwiń profil wysokości'
                                : 'Rozwiń profil wysokości',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.keyboard_arrow_up_rounded,
                              size: 22,
                              color: tokens.inkSecondary,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: isExpanded && _hasProfile
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: _LiveSplitScrubChart(
                        profile: profile!,
                        places: places,
                        totalCoordsDistanceM: totalCoordsDistanceM,
                        progress: progress,
                        scrubPreview: scrubPreview,
                        routeColor: effectiveColor,
                        onScrubChanged: onScrubChanged,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressHairline extends StatelessWidget {
  const _ProgressHairline({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 3,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth * fraction.clamp(0.0, 1.0);
            return Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: tokens.lineSubtle)),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: width,
                  child: ColoredBox(color: color),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LiveSplitScrubChart extends StatelessWidget {
  const _LiveSplitScrubChart({
    required this.profile,
    required this.places,
    required this.totalCoordsDistanceM,
    required this.progress,
    required this.scrubPreview,
    required this.routeColor,
    required this.onScrubChanged,
  });

  final List<ElevationSample> profile;
  final List<RouteProfilePlace> places;
  final double totalCoordsDistanceM;
  final NavProgress progress;
  final ScrubPreview? scrubPreview;
  final Color routeColor;
  final ValueChanged<double?> onScrubChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final geometry = buildElevationChartGeometry(
          profile,
          constraints.maxWidth,
        );
        if (geometry == null) return const SizedBox.shrink();

        final plottedPois = buildPlottedPois(
          geometry: geometry,
          profile: profile,
          pois: places,
          totalCoordsM: totalCoordsDistanceM,
        );

        final scale = totalCoordsDistanceM > 0
            ? geometry.totalDistM / totalCoordsDistanceM
            : 1.0;
        final liveProfileDistM = (progress.distanceDoneM * scale).clamp(
          0.0,
          geometry.totalDistM,
        );
        final liveElevationM = sampleElevationAtDistance(
          profile,
          liveProfileDistM,
        );

        return Semantics(
          label: 'Interaktywny profil wysokości nawigacji',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) =>
                onScrubChanged(geometry.distanceForX(d.localPosition.dx)),
            onTapUp: (_) => onScrubChanged(null),
            onTapCancel: () => onScrubChanged(null),
            onHorizontalDragStart: (d) =>
                onScrubChanged(geometry.distanceForX(d.localPosition.dx)),
            onHorizontalDragUpdate: (d) =>
                onScrubChanged(geometry.distanceForX(d.localPosition.dx)),
            onHorizontalDragEnd: (_) => onScrubChanged(null),
            onHorizontalDragCancel: () => onScrubChanged(null),
            child: SizedBox(
              height: 152,
              width: constraints.maxWidth,
              child: CustomPaint(
                painter: LiveElevationPainter(
                  geometry: geometry,
                  plottedPois: plottedPois,
                  liveProfileDistM: liveProfileDistM,
                  liveElevationM: liveElevationM,
                  scrubPreview: scrubPreview,
                  tokens: tokens,
                  routeColor: routeColor,
                  textScaler: MediaQuery.textScalerOf(context),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
