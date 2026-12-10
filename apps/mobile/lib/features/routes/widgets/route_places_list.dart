import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/model/map_models.dart';

/// Grouped list of peaks, saddles, and mountain huts located along the route.
class RoutePlacesList extends StatelessWidget {
  const RoutePlacesList({
    super.key,
    required this.places,
    required this.activePoiId,
    required this.onSelectPoi,
  });

  final List<RouteProfilePlace> places;
  final String? activePoiId;
  final ValueChanged<RouteProfilePlace> onSelectPoi;

  @override
  Widget build(BuildContext context) {
    if (places.isEmpty) return const SizedBox.shrink();

    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return RidgeSectionSurface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text('Punkty na trasie', style: textTheme.titleMedium),
                ),
                Text(
                  '${places.length}',
                  style: tokens.telemetryStyle(
                    fontSize: 12,
                    color: tokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: tokens.lineSubtle),
          for (var i = 0; i < places.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 64, color: tokens.lineSubtle),
            _RoutePoiRow(
              place: places[i],
              selected: places[i].id == activePoiId,
              onTap: () => onSelectPoi(places[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoutePoiRow extends StatelessWidget {
  const _RoutePoiRow({
    required this.place,
    required this.selected,
    required this.onTap,
  });

  final RouteProfilePlace place;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final (IconData icon, Color toneColor, Color toneBg) = switch (place.kind) {
      'hut' => (Icons.cabin_outlined, tokens.info, tokens.infoSoft),
      'saddle' => (
        Icons.landscape_outlined,
        tokens.success,
        tokens.successSoft,
      ),
      _ => (Icons.terrain_outlined, tokens.warning, tokens.warningSoft),
    };

    return Material(
      color: selected ? tokens.accentSoft : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: toneBg,
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    border: Border.all(
                      color: toneColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(icon, size: 18, color: toneColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        place.name,
                        style: textTheme.titleSmall?.copyWith(
                          color: selected ? tokens.accent : tokens.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            place.polishKindLabel,
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.inkMuted,
                            ),
                          ),
                          if (place.elevationM != null) ...[
                            Text(
                              '·',
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                            Text(
                              '${place.elevationM} m n.p.m.',
                              style: tokens.telemetryStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(place.routeDistanceM / 1000).toStringAsFixed(1)} km',
                  style: tokens.telemetryStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? tokens.accent : tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
