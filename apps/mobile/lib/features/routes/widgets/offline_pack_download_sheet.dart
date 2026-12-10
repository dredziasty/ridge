import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/corridor_builder.dart';
import '../../../shared/ui/ui.dart';
import '../../map/model/map_models.dart';
import '../../map/model/offline_pack_models.dart';
import '../model/route_detail_models.dart';

/// Selection confirmed by the user in `OfflinePackDownloadSheet`.
@immutable
class OfflineDownloadSelection {
  const OfflineDownloadSelection({
    required this.basemap,
    required this.maxZoom,
    required this.includeVectorTrails,
  });

  final BasemapProvider basemap;
  final int maxZoom;
  final bool includeVectorTrails;
}

/// Pre-download confirmation modal displaying selected basemap, zoom ceiling,
/// 1.5 km corridor savings, deterministic tile count, and MB estimate.
class OfflinePackDownloadSheet extends StatefulWidget {
  const OfflinePackDownloadSheet({
    super.key,
    required this.route,
    required this.basemaps,
    required this.initialBasemap,
    required this.trailsAvailable,
  });

  final SavedRoute route;
  final List<BasemapProvider> basemaps;
  final BasemapProvider initialBasemap;
  final bool trailsAvailable;

  @override
  State<OfflinePackDownloadSheet> createState() =>
      _OfflinePackDownloadSheetState();
}

class _OfflinePackDownloadSheetState extends State<OfflinePackDownloadSheet> {
  late BasemapProvider _selectedBasemap;
  late int _selectedMaxZoom;
  late bool _includeVectorTrails;

  @override
  void initState() {
    super.initState();
    _selectedBasemap = widget.initialBasemap;
    _selectedMaxZoom = _clampZoomForProvider(
      defaultOfflineMaxZoom,
      _selectedBasemap,
    );
    _includeVectorTrails = widget.trailsAvailable;
  }

  int _clampZoomForProvider(int desired, BasemapProvider provider) {
    final ceiling = math.min(provider.maxZoom, defaultOfflineMaxZoom);
    return desired.clamp(
      defaultOfflineMinZoom,
      math.max(defaultOfflineMinZoom, ceiling),
    );
  }

  List<int> _zoomOptionsFor(BasemapProvider provider) {
    final maxAllowed = math.min(provider.maxZoom, defaultOfflineMaxZoom);
    final candidates = <int>[
      13,
      14,
      15,
    ].where((z) => z <= maxAllowed && z >= defaultOfflineMinZoom).toList();
    if (candidates.isEmpty) {
      return <int>[math.max(defaultOfflineMinZoom, maxAllowed)];
    }
    return candidates;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final rasterBasemaps = widget.basemaps
        .where((b) => b.kind == BasemapKind.raster && b.enabled)
        .toList(growable: false);
    final choices = rasterBasemaps.isNotEmpty
        ? rasterBasemaps
        : <BasemapProvider>[_selectedBasemap];
    final zoomOptions = _zoomOptionsFor(_selectedBasemap);

    final estimate = estimateCorridorTiles(
      coords: widget.route.routeCoords,
      providerMaxZoom: _selectedBasemap.maxZoom,
      minZoom: defaultOfflineMinZoom,
      zoomCeiling: _selectedMaxZoom,
      includeVectorTrails: _includeVectorTrails && widget.trailsAvailable,
      basemapGroup: _selectedBasemap.group,
      isRetinaTiles: _selectedBasemap.url.contains('@2x'),
      tileSize: _selectedBasemap.tileSize,
    );

    final sizeLabel = formatBytesPolish(estimate.estimatedBytes);
    final zoomLabel =
        'z${estimate.minZoom}\u2011z${estimate.rasterMaxZoom}'
        '${estimate.includeVectorTrails ? ' + szlaki z${estimate.minZoom}\u2011z${estimate.trailsMaxZoom}' : ''}';

    return RidgeBottomSheetShell(
      title: 'Pobierz trasę offline',
      subtitle: widget.route.name,
      maxHeightFactor: 0.86,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Mapa bazowa',
              style: textTheme.labelMedium?.copyWith(
                color: tokens.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedBasemap.id,
              isExpanded: true,
              dropdownColor: tokens.surface,
              items: [
                for (final provider in choices)
                  DropdownMenuItem(
                    value: provider.id,
                    child: Text(provider.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (id) {
                if (id == null) return;
                final picked = choices.firstWhere(
                  (p) => p.id == id,
                  orElse: () => _selectedBasemap,
                );
                setState(() {
                  _selectedBasemap = picked;
                  _selectedMaxZoom = _clampZoomForProvider(
                    _selectedMaxZoom,
                    picked,
                  );
                });
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Maksymalne zbliżenie',
              style: textTheme.labelMedium?.copyWith(
                color: tokens.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.elevated,
                borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                border: Border.all(color: tokens.lineSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    for (final z in zoomOptions)
                      Expanded(
                        child: Material(
                          color: _selectedMaxZoom == z
                              ? tokens.accentSoft
                              : Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              RidgeTokens.radiusSm,
                            ),
                            side: _selectedMaxZoom == z
                                ? BorderSide(
                                    color: tokens.accent.withValues(alpha: 0.5),
                                  )
                                : BorderSide.none,
                          ),
                          child: InkWell(
                            onTap: () => setState(() => _selectedMaxZoom = z),
                            borderRadius: BorderRadius.circular(
                              RidgeTokens.radiusSm,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Center(
                                child: Text(
                                  'z$z',
                                  style: tokens.telemetryStyle(
                                    fontSize: 13,
                                    color: _selectedMaxZoom == z
                                        ? tokens.accent
                                        : tokens.inkSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.trailsAvailable) ...[
              const SizedBox(height: 14),
              Material(
                color: tokens.elevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                  side: BorderSide(color: tokens.lineSubtle),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  value: _includeVectorTrails,
                  onChanged: (v) => setState(() => _includeVectorTrails = v),
                  title: Text('Szlaki piesze', style: textTheme.titleSmall),
                  subtitle: Text(
                    'Wektorowe oznaczenia PTTK w korytarzu trasy',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                  activeTrackColor: tokens.accent,
                  activeThumbColor: tokens.onAccent,
                ),
              ),
            ],
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.elevated,
                borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                border: Border.all(color: tokens.line),
              ),
              child: Column(
                children: [
                  _EstimateRow(
                    label: 'Korytarz trasy',
                    value: '1.5\u00A0km (${estimate.boxes.length}\u00A0reg.)',
                  ),
                  Divider(height: 1, color: tokens.lineSubtle),
                  _EstimateRow(label: 'Zakres zbliżeń', value: zoomLabel),
                  Divider(height: 1, color: tokens.lineSubtle),
                  _EstimateRow(
                    label: 'Szacowane kafelki',
                    value: estimate.savingsPercent >= 10
                        ? '${estimate.totalTileCount} (−${estimate.savingsPercent}% obszaru)'
                        : '${estimate.totalTileCount}',
                  ),
                  Divider(height: 1, color: tokens.lineSubtle),
                  _EstimateRow(
                    label: 'Szacowany rozmiar',
                    value: '~$sizeLabel',
                    emphasize: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            RidgePrimaryButton(
              label: 'Pobierz (~$sizeLabel)',
              icon: Icons.download_for_offline_outlined,
              onPressed: () {
                Navigator.of(context).pop(
                  OfflineDownloadSelection(
                    basemap: _selectedBasemap,
                    maxZoom: _selectedMaxZoom,
                    includeVectorTrails:
                        _includeVectorTrails && widget.trailsAvailable,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EstimateRow extends StatelessWidget {
  const _EstimateRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: tokens.inkSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: tokens.telemetryStyle(
                fontSize: emphasize ? 13 : 12,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                color: emphasize ? tokens.ink : tokens.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
