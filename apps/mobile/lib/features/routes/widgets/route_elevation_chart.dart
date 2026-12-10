import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../../map/model/map_models.dart';
import '../model/elevation_chart_model.dart';
import 'elevation_profile_painter.dart';

/// Interactive touch-scrubbable elevation profile with along-route peak/saddle/hut markers.
class RouteElevationChart extends StatelessWidget {
  const RouteElevationChart({
    super.key,
    required this.profile,
    required this.places,
    required this.totalCoordsDistanceM,
    required this.scrubPoint,
    required this.activePoiId,
    required this.onScrubChanged,
    this.routeColor,
  });

  final List<ElevationSample>? profile;
  final List<RouteProfilePlace> places;
  final double totalCoordsDistanceM;
  final RouteHoverPoint? scrubPoint;
  final String? activePoiId;
  final void Function(double? distanceM, {String? poiId}) onScrubChanged;
  final Color? routeColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveRouteColor = routeColor != null
        ? RouteColors.adaptForChartSurface(routeColor!, isDark: isDark)
        : tokens.accent;

    if (profile == null || profile!.length < 2) {
      return RidgeSectionSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Profil wysokości', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Brak danych wysokościowych dla tej trasy.',
              style: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
            ),
          ],
        ),
      );
    }

    return RidgeSectionSurface(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: LayoutBuilder(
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
          final scrubX = scrubPoint != null
              ? geometry.xForDistance(scrubPoint!.distanceM)
              : null;
          final activePoi = findNearestPlottedPoi(
            plottedPois,
            activePoiId: activePoiId,
            scrubX: scrubX,
          );

          void handleTouchX(double localX) {
            final distM = geometry.distanceForX(localX);
            final snapped = findNearestPlottedPoi(
              plottedPois,
              scrubX: geometry.xForDistance(distM),
            );
            onScrubChanged(distM, poiId: snapped?.poi.id);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Profil wysokości',
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (scrubPoint != null)
                    RidgeGhostButton(
                      label: 'Wyczyść',
                      onPressed: () => onScrubChanged(null),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _ScrubReadoutBar(
                scrubPoint: scrubPoint,
                activePoi: activePoi,
                hasPois: plottedPois.isNotEmpty,
              ),
              const SizedBox(height: 6),
              Semantics(
                label: 'Interaktywny wykres profilu wysokościowego trasy',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => handleTouchX(d.localPosition.dx),
                  onHorizontalDragStart: (d) =>
                      handleTouchX(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) =>
                      handleTouchX(d.localPosition.dx),
                  child: SizedBox(
                    height: ElevationChartMetrics.chartHeight,
                    width: constraints.maxWidth,
                    child: CustomPaint(
                      painter: ElevationProfilePainter(
                        geometry: geometry,
                        plottedPois: plottedPois,
                        scrubPoint: scrubPoint,
                        activePoiId: activePoi?.poi.id,
                        tokens: tokens,
                        routeColor: effectiveRouteColor,
                        textScaler: MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScrubReadoutBar extends StatelessWidget {
  const _ScrubReadoutBar({
    required this.scrubPoint,
    required this.activePoi,
    required this.hasPois,
  });

  final RouteHoverPoint? scrubPoint;
  final PlottedPoi? activePoi;
  final bool hasPois;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    if (scrubPoint == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dotknij lub przesuń po wykresie',
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
          if (hasPois) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _PoiLegendItem(
                  shape: PoiMarkerShape.peak,
                  color: tokens.warning,
                  label: 'Szczyt',
                ),
                _PoiLegendItem(
                  shape: PoiMarkerShape.saddle,
                  color: tokens.success,
                  label: 'Przełęcz',
                ),
                _PoiLegendItem(
                  shape: PoiMarkerShape.hut,
                  color: tokens.info,
                  label: 'Schronisko',
                ),
              ],
            ),
          ],
        ],
      );
    }

    final hp = scrubPoint!;
    final gradeSign = hp.gradePct >= 0 ? '+' : '';
    final gradeColor = hp.gradePct >= 12
        ? tokens.danger
        : hp.gradePct >= 6
        ? tokens.accent
        : hp.gradePct <= -12
        ? tokens.info
        : tokens.inkSecondary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${(hp.distanceM / 1000).toStringAsFixed(2)} km',
              style: tokens.telemetryStyle(fontSize: 12, color: tokens.ink),
            ),
            Text(
              '${hp.elevationM.round()} m n.p.m.',
              style: tokens.telemetryStyle(fontSize: 12, color: tokens.ink),
            ),
            Text(
              '$gradeSign${hp.gradePct.toStringAsFixed(1)}%',
              style: tokens.telemetryStyle(fontSize: 12, color: gradeColor),
            ),
            if (activePoi != null)
              Text(
                activePoi!.poi.name,
                style: textTheme.labelMedium?.copyWith(color: tokens.accent),
              ),
          ],
        ),
      ),
    );
  }
}

class _PoiLegendItem extends StatelessWidget {
  const _PoiLegendItem({
    required this.shape,
    required this.color,
    required this.label,
  });

  final PoiMarkerShape shape;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: const Size(10, 10),
          painter: PoiLegendMarkerPainter(shape: shape, color: color),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
        ),
      ],
    );
  }
}
