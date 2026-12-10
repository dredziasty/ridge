import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/trail_colors.dart';
import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';
import 'basemap_group_card.dart';

/// Material 3 modal sheet for selecting the active basemap and vector trails overlay.
class LayerSelectorSheet extends StatelessWidget {
  const LayerSelectorSheet({
    super.key,
    required this.groupedBasemaps,
    required this.activeBasemapId,
    required this.showVectorTrails,
    required this.trailsAvailable,
    required this.isLoading,
    required this.errorMessage,
    required this.onSelectBasemap,
    required this.onToggleVectorTrails,
    required this.onRetryLoad,
    this.planningRouteColorHex = RouteColors.defaultPlanningHex,
    this.displayRouteColorHex = RouteColors.defaultDisplayHex,
    this.onPlanningColorChanged,
    this.onDisplayColorChanged,
  });

  final Map<String, List<BasemapProvider>> groupedBasemaps;
  final String? activeBasemapId;
  final bool showVectorTrails;
  final bool trailsAvailable;
  final bool isLoading;
  final String? errorMessage;
  final ValueChanged<String> onSelectBasemap;
  final ValueChanged<bool> onToggleVectorTrails;
  final VoidCallback onRetryLoad;
  final String planningRouteColorHex;
  final String displayRouteColorHex;
  final ValueChanged<String>? onPlanningColorChanged;
  final ValueChanged<String>? onDisplayColorChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final sortedGroups = sortBasemapGroups(groupedBasemaps);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: viewportHeight > 0
              ? viewportHeight * 0.78
              : double.infinity,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(RidgeTokens.radiusLg),
            ),
            border: Border(top: BorderSide(color: tokens.line)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 4),
                  decoration: BoxDecoration(
                    color: tokens.lineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Warstwy mapy', style: textTheme.titleLarge),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Zamknij',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        Icons.close_rounded,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: tokens.lineSubtle),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _VectorTrailsToggleCard(
                        enabled: showVectorTrails,
                        available: trailsAvailable,
                        isLoading: isLoading,
                        onChanged: onToggleVectorTrails,
                      ),
                      if (onPlanningColorChanged != null &&
                          onDisplayColorChanged != null) ...[
                        const SizedBox(height: 14),
                        _RouteColorsCard(
                          planningHex: planningRouteColorHex,
                          displayHex: displayRouteColorHex,
                          onPlanningChanged: onPlanningColorChanged!,
                          onDisplayChanged: onDisplayColorChanged!,
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (errorMessage != null) ...[
                        RidgeInlineBanner(
                          message: errorMessage!,
                          tone: RidgeTone.warning,
                          actionLabel: 'Ponów',
                          onAction: onRetryLoad,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (isLoading && sortedGroups.isEmpty) ...[
                        const RidgeSkeletonBox(height: 56),
                        const SizedBox(height: 8),
                        const RidgeSkeletonBox(height: 56),
                      ] else if (sortedGroups.isEmpty) ...[
                        RidgeEmptyState(
                          icon: Icons.layers_clear_outlined,
                          title: 'Brak podkładów mapy',
                          description:
                              'Nie udało się pobrać listy podkładów z serwera Ridge.',
                          actionLabel: 'Odśwież',
                          onAction: onRetryLoad,
                        ),
                      ] else ...[
                        for (var i = 0; i < sortedGroups.length; i++) ...[
                          if (i > 0) const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.only(left: 2, bottom: 6),
                            child: Text(
                              localizeBasemapGroupLabel(sortedGroups[i].key),
                              style: textTheme.labelMedium?.copyWith(
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ),
                          BasemapGroupCard(
                            basemaps: sortedGroups[i].value,
                            activeBasemapId: activeBasemapId,
                            onSelectBasemap: onSelectBasemap,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VectorTrailsToggleCard extends StatelessWidget {
  const _VectorTrailsToggleCard({
    required this.enabled,
    required this.available,
    required this.isLoading,
    required this.onChanged,
  });

  final bool enabled;
  final bool available;
  final bool isLoading;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: tokens.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        side: BorderSide(color: tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        value: enabled && available,
        onChanged: available ? onChanged : null,
        activeThumbColor: tokens.onAccent,
        activeTrackColor: tokens.accent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        title: Text('Szlaki piesze', style: textTheme.titleSmall),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: available
              ? Row(
                  children: [
                    for (final hex in TrailColors.pttkSwatchHex) ...[
                      Container(
                        width: 18,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          borderRadius: BorderRadius.circular(2.5),
                          border: Border.all(
                            color: isDark && hex == TrailColors.blackHex
                                ? Colors.white.withValues(alpha: 0.5)
                                : tokens.lineStrong,
                            width: isDark && hex == TrailColors.blackHex
                                ? 1.0
                                : 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ],
                )
              : Text(
                  isLoading ? 'Ładowanie…' : 'Niedostępne na serwerze',
                  style: textTheme.bodySmall,
                ),
        ),
      ),
    );
  }
}

class _RouteColorsCard extends StatelessWidget {
  const _RouteColorsCard({
    required this.planningHex,
    required this.displayHex,
    required this.onPlanningChanged,
    required this.onDisplayChanged,
  });

  final String planningHex;
  final String displayHex;
  final ValueChanged<String> onPlanningChanged;
  final ValueChanged<String> onDisplayChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Kolory tras', style: textTheme.titleSmall),
            const SizedBox(height: 10),
            RouteColorPickerSection(
              planningHex: planningHex,
              displayHex: displayHex,
              onPlanningChanged: onPlanningChanged,
              onDisplayChanged: onDisplayChanged,
            ),
          ],
        ),
      ),
    );
  }
}
