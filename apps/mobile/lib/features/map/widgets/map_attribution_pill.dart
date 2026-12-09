import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import 'map_search_pill.dart';

/// Compact frosted basemap attribution pill anchored at the bottom-left of the map.
class MapAttributionPill extends StatelessWidget {
  const MapAttributionPill({
    super.key,
    required this.attribution,
    required this.onTap,
  });

  final String attribution;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final clean = attribution.trim();
    if (clean.isEmpty) return const SizedBox.shrink();

    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      label: 'Źródło mapy: $clean',
      child: FrostedHudFrame(
        radius: RidgeTokens.radiusSm,
        fillColor: tokens.surface.withValues(
          alpha: disableAnimations ? 0.94 : 0.80,
        ),
        borderColor: tokens.line,
        blurSigma: 10,
        elevatedShadow: false,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 12,
                    color: tokens.inkSecondary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      clean,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                        color: tokens.inkSecondary,
                      ),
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
