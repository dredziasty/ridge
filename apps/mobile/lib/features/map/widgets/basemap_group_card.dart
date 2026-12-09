import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

/// Hairline-separated inset list of basemap providers belonging to one category.
class BasemapGroupCard extends StatelessWidget {
  const BasemapGroupCard({
    super.key,
    required this.basemaps,
    required this.activeBasemapId,
    required this.onSelectBasemap,
  });

  final List<BasemapProvider> basemaps;
  final String? activeBasemapId;
  final ValueChanged<String> onSelectBasemap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return Material(
      color: tokens.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        side: BorderSide(color: tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < basemaps.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 14,
                color: tokens.lineSubtle,
              ),
            _BasemapRow(
              basemap: basemaps[i],
              selected: basemaps[i].id == activeBasemapId,
              onTap: () => onSelectBasemap(basemaps[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _BasemapRow extends StatelessWidget {
  const _BasemapRow({
    required this.basemap,
    required this.selected,
    required this.onTap,
  });

  final BasemapProvider basemap;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return ColoredBox(
      color: selected ? tokens.accentSoft : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        basemap.name,
                        style: textTheme.titleSmall?.copyWith(
                          color: selected ? tokens.accent : tokens.ink,
                        ),
                      ),
                      if (basemap.attribution.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          basemap.attribution,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'z${basemap.maxZoom}',
                  style: tokens.telemetryStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: selected ? tokens.accent : tokens.inkMuted,
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? tokens.accent : tokens.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Orders basemap groups so topographic mountain maps appear first.
List<MapEntry<String, List<BasemapProvider>>> sortBasemapGroups(
  Map<String, List<BasemapProvider>> grouped,
) {
  int rank(String raw) => switch (raw.trim().toLowerCase()) {
    'topographic' || 'mapy topograficzne' || 'outdoor' => 0,
    'standard' || 'standardowe' => 1,
    'satellite' || 'satelitarne' => 2,
    _ => 3,
  };
  final entries = grouped.entries.toList(growable: false);
  entries.sort((a, b) {
    final cmp = rank(a.key).compareTo(rank(b.key));
    return cmp != 0 ? cmp : a.key.compareTo(b.key);
  });
  return entries;
}

/// Localizes standard server-provided basemap group keys into Polish labels.
String localizeBasemapGroupLabel(String raw) {
  return switch (raw.trim().toLowerCase()) {
    'topographic' => 'Topograficzne',
    'satellite' => 'Satelitarne',
    'standard' => 'Standardowe',
    'outdoor' => 'Turystyczne',
    'hybrid' => 'Hybrydowe',
    _ => raw,
  };
}
