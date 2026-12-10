import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/corridor_builder.dart';
import '../../../shared/ui/ui.dart';
import '../../map/model/map_models.dart';
import '../../map/model/offline_pack_models.dart';
import '../model/route_detail_models.dart';

/// Active download progress body for `RouteOfflineSection`.
class RouteOfflineDownloadingBody extends StatelessWidget {
  const RouteOfflineDownloadingBody({
    super.key,
    required this.live,
    required this.onCancel,
  });

  final OfflineDownloadProgressState live;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: live.progress > 0 ? live.progress : null,
            minHeight: 6,
            backgroundColor: tokens.elevated,
            valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
          ),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.inkSecondary),
            children: [
              const TextSpan(text: 'Regiony '),
              TextSpan(
                text: '${live.completedBoxes}/${live.totalBoxes}',
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.inkSecondary,
                ),
              ),
              const TextSpan(text: ' · '),
              TextSpan(
                text: '${live.completedTiles}',
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.inkSecondary,
                ),
              ),
              const TextSpan(text: ' kafelków · '),
              TextSpan(
                text: formatBytesPolish(live.downloadedBytes),
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RidgeSecondaryButton(
          label: live.isCancelling ? 'Anulowanie…' : 'Anuluj pobieranie',
          icon: Icons.close_rounded,
          fullWidth: true,
          onPressed: live.isCancelling ? null : onCancel,
        ),
      ],
    );
  }
}

/// Ready-offline summary body with refresh and delete controls.
class RouteOfflineReadyBody extends StatelessWidget {
  const RouteOfflineReadyBody({
    super.key,
    required this.pack,
    required this.onRefresh,
    required this.onDelete,
  });

  final OfflinePackRecord pack;
  final VoidCallback onRefresh;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final bodyStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: tokens.inkSecondary);
    final monoStyle = tokens.telemetryStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: tokens.inkSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            style: bodyStyle,
            children: [
              TextSpan(text: '${pack.effectiveBasemapLabel} · '),
              TextSpan(text: pack.zoomRangeLabel, style: monoStyle),
              const TextSpan(text: ' · '),
              TextSpan(text: pack.formattedSize, style: monoStyle),
              if (pack.downloadedAt != null) ...[
                const TextSpan(text: ' · '),
                TextSpan(
                  text: formatPackDatePolish(pack.downloadedAt!),
                  style: monoStyle,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: RidgeSecondaryButton(
                  label: 'Odśwież',
                  icon: Icons.refresh_rounded,
                  fullWidth: true,
                  onPressed: onRefresh,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RidgeDangerButton(
                  label: 'Usuń',
                  icon: Icons.delete_outline_rounded,
                  fullWidth: true,
                  onPressed: onDelete,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Partial/failed recovery body with retry and delete actions.
class RouteOfflineRetryBody extends StatelessWidget {
  const RouteOfflineRetryBody({
    super.key,
    required this.pack,
    required this.onRetry,
    required this.onDelete,
  });

  final OfflinePackRecord pack;
  final VoidCallback onRetry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RidgeInlineBanner(
          message:
              pack.errorMessage ??
              'Pobieranie pakietu offline zostało przerwane.',
          tone: pack.status == OfflinePackStatus.partial
              ? RidgeTone.warning
              : RidgeTone.danger,
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: RidgeSecondaryButton(
                  label: 'Ponów',
                  icon: Icons.refresh_rounded,
                  fullWidth: true,
                  onPressed: onRetry,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RidgeDangerButton(
                  label: 'Usuń',
                  icon: Icons.delete_outline_rounded,
                  fullWidth: true,
                  onPressed: onDelete,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Default not-downloaded body with 1.5 km corridor estimate preview and download trigger.
class RouteOfflineNotDownloadedBody extends StatelessWidget {
  const RouteOfflineNotDownloadedBody({
    super.key,
    required this.route,
    required this.activeBasemap,
    required this.trailsAvailable,
    required this.onDownload,
  });

  final SavedRoute route;
  final BasemapProvider? activeBasemap;
  final bool trailsAvailable;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    CorridorEstimate? preview;
    if (route.hasGeometry && activeBasemap != null) {
      preview = estimateCorridorTiles(
        coords: route.routeCoords,
        providerMaxZoom: activeBasemap!.maxZoom,
        includeVectorTrails: trailsAvailable,
        basemapGroup: activeBasemap!.group,
        isRetinaTiles: activeBasemap!.url.contains('@2x'),
        tileSize: activeBasemap!.tileSize,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Zapisz korytarz 1.5\u00A0km wokół trasy (kafelki mapy, szlaki piesze, profil i punkty) do użycia w trybie samolotowym.',
          style: textTheme.bodyMedium?.copyWith(color: tokens.inkSecondary),
        ),
        if (preview != null) ...[
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              children: [
                const TextSpan(text: 'Szacunek: '),
                TextSpan(
                  text: '~${preview.totalTileCount}',
                  style: tokens.telemetryStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.inkMuted,
                  ),
                ),
                const TextSpan(text: ' kafelków'),
                if (preview.savingsPercent >= 10)
                  TextSpan(
                    text: ' (−${preview.savingsPercent}%)',
                    style: tokens.telemetryStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.inkMuted,
                    ),
                  ),
                const TextSpan(text: ' · '),
                TextSpan(
                  text: '~${formatBytesPolish(preview.estimatedBytes)}',
                  style: tokens.telemetryStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.inkMuted,
                  ),
                ),
                const TextSpan(text: ' ('),
                TextSpan(
                  text: 'z${preview.minZoom}\u2011z${preview.rasterMaxZoom}',
                  style: tokens.telemetryStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.inkMuted,
                  ),
                ),
                const TextSpan(text: ')'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        RidgeSecondaryButton(
          label: 'Pobierz offline',
          icon: Icons.download_for_offline_outlined,
          fullWidth: true,
          onPressed: route.hasGeometry ? onDownload : null,
        ),
      ],
    );
  }
}
