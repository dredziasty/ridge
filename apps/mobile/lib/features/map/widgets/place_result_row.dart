import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

/// Single selectable peak, hut, saddle, or locality row inside `PlaceSearchSheet`.
class PlaceResultRow extends StatelessWidget {
  const PlaceResultRow({
    super.key,
    required this.place,
    required this.showRemove,
    required this.onTap,
    required this.onRemove,
  });

  final PlaceResult place;
  final bool showRemove;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  IconData _iconForKind(String kind) {
    return switch (kind) {
      'peak' || 'ridge' => Icons.terrain_rounded,
      'saddle' => Icons.landscape_rounded,
      'hut' => Icons.cabin_rounded,
      'lake' => Icons.water_rounded,
      'valley' => Icons.forest_rounded,
      'parking' => Icons.local_parking_rounded,
      _ => Icons.place_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: tokens.elevated,
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    border: Border.all(color: tokens.lineSubtle),
                  ),
                  child: Icon(
                    _iconForKind(place.kind),
                    size: 18,
                    color: tokens.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        place.altName != null && place.altName!.isNotEmpty
                            ? '${place.name} (${place.altName})'
                            : place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              place.polishKindLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall,
                            ),
                          ),
                          if (place.elevationM != null) ...[
                            Text(' · ', style: textTheme.bodySmall),
                            Text(
                              '${place.elevationM} m n.p.m.',
                              style: tokens.telemetryStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (showRemove)
                  IconButton(
                    tooltip: 'Usuń z ostatnich',
                    onPressed: onRemove,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: tokens.inkMuted,
                    ),
                  )
                else
                  Icon(
                    Icons.north_east_rounded,
                    size: 18,
                    color: tokens.inkMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
