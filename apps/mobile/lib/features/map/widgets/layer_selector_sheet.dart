import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/trail_colors.dart';
import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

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

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    final viewportHeight = MediaQuery.sizeOf(context).height;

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
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'NAKŁADKI',
                        style: textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _VectorTrailsToggleCard(
                        enabled: showVectorTrails,
                        available: trailsAvailable,
                        onChanged: onToggleVectorTrails,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'PODKŁAD MAPY',
                        style: textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (errorMessage != null) ...[
                        RidgeInlineBanner(
                          message: errorMessage!,
                          tone: RidgeTone.warning,
                          actionLabel: 'Ponów',
                          onAction: onRetryLoad,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (isLoading && groupedBasemaps.isEmpty) ...[
                        const RidgeSkeletonBox(height: 56),
                        const SizedBox(height: 8),
                        const RidgeSkeletonBox(height: 56),
                      ] else if (groupedBasemaps.isEmpty) ...[
                        RidgeEmptyState(
                          icon: Icons.layers_clear_outlined,
                          title: 'Brak podkładów mapy',
                          description:
                              'Nie udało się pobrać listy podkładów z serwera Ridge.',
                          actionLabel: 'Odśwież',
                          onAction: onRetryLoad,
                        ),
                      ] else ...[
                        for (final entry in groupedBasemaps.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 6),
                            child: Text(
                              entry.key,
                              style: textTheme.labelMedium?.copyWith(
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ),
                          for (final basemap in entry.value) ...[
                            _BasemapRow(
                              basemap: basemap,
                              selected: basemap.id == activeBasemapId,
                              onTap: () => onSelectBasemap(basemap.id),
                            ),
                            const SizedBox(height: 8),
                          ],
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
    required this.onChanged,
  });

  final bool enabled;
  final bool available;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: enabled && available ? tokens.accentSoft : tokens.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        side: BorderSide(
          color: enabled && available
              ? tokens.accent.withValues(alpha: 0.45)
              : tokens.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        value: enabled && available,
        onChanged: available ? onChanged : null,
        activeThumbColor: tokens.onAccent,
        activeTrackColor: tokens.accent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        title: Text('Szlaki piesze (wektorowe)', style: textTheme.titleSmall),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                available
                    ? 'Oznaczenia PTTK/OSM · z4–z14'
                    : 'Archiwum szlaków niedostępne na serwerze',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final hex in TrailColors.pttkSwatchHex) ...[
                    Container(
                      width: 16,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Color(hex),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
              ),
            ],
          ),
        ),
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

    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? tokens.accentSoft : tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(
          color: selected ? tokens.accent.withValues(alpha: 0.5) : tokens.line,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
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
      ),
    );
  }
}
