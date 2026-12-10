import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/state/map_controller.dart';
import '../../map/state/offline_pack_manager.dart';
import '../model/route_detail_models.dart';
import 'offline_pack_download_sheet.dart';
import 'route_offline_states.dart';

/// `"Dostępność offline"` section on `RouteDetailScreen` with corridor estimate,
/// live progress bar, cancel/retry, and clean deletion confirmation.
class RouteOfflineSection extends ConsumerWidget {
  const RouteOfflineSection({super.key, required this.route});

  final SavedRoute route;

  Future<void> _openDownloadSheet(
    BuildContext context,
    WidgetRef ref,
    MapViewState mapState,
  ) async {
    final activeBasemap = mapState.activeBasemap;
    if (activeBasemap == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Brak aktywnej mapy bazowej — połącz się z serwerem.'),
        ),
      );
      return;
    }

    final selection = await showModalBottomSheet<OfflineDownloadSelection>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OfflinePackDownloadSheet(
        route: route,
        basemaps: mapState.mapConfig?.enabledBasemaps ?? [activeBasemap],
        initialBasemap: activeBasemap,
        trailsAvailable: mapState.trailsAvailable,
      ),
    );
    if (selection == null || !context.mounted) return;

    unawaited(
      ref
          .read(offlinePackManagerProvider.notifier)
          .downloadRoutePack(
            route: route,
            basemap: selection.basemap,
            maxZoom: selection.maxZoom,
            includeVectorTrails: selection.includeVectorTrails,
          ),
    );
  }

  Future<void> _confirmDeletePack(
    BuildContext context,
    WidgetRef ref,
    OfflinePackRecord pack,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Usunąć dane offline?'),
        content: Text(
          'Pobrane kafelki korytarza dla „${route.name}” (${pack.formattedSize}) zostaną usunięte z urządzenia.',
        ),
        actions: [
          RidgeGhostButton(
            label: 'Anuluj',
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          RidgeDangerButton(
            label: 'Usuń',
            fullWidth: false,
            solid: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(offlinePackManagerProvider.notifier).deletePack(pack);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packsState = ref.watch(offlinePackManagerProvider);
    final manager = ref.read(offlinePackManagerProvider.notifier);
    final mapState = ref.watch(mapControllerProvider);
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    final pack = packsState.packForRoute(route.id);
    final live = packsState.activeDownloadForRoute(route.id);

    return RidgeSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Dostępność offline', style: textTheme.titleMedium),
              ),
              if (live != null)
                RidgeStatusPill(
                  label: '${live.percent}%',
                  icon: Icons.downloading_rounded,
                  tone: RidgeTone.accent,
                )
              else if (pack != null && pack.isReady)
                const RidgeStatusPill(
                  label: 'Gotowa offline',
                  icon: Icons.offline_pin_outlined,
                  tone: RidgeTone.success,
                )
              else if (pack != null && pack.canRetry)
                RidgeStatusPill(
                  label: pack.status.polishLabel,
                  icon: Icons.warning_amber_rounded,
                  tone: pack.status == OfflinePackStatus.partial
                      ? RidgeTone.warning
                      : RidgeTone.danger,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (live != null)
            RouteOfflineDownloadingBody(
              live: live,
              onCancel: () => manager.cancelDownload(route.id),
            )
          else if (pack != null && pack.isReady)
            RouteOfflineReadyBody(
              pack: pack,
              onRefresh: () => manager.retryOrRefreshPack(pack),
              onDelete: () => _confirmDeletePack(context, ref, pack),
            )
          else if (pack != null && pack.canRetry)
            RouteOfflineRetryBody(
              pack: pack,
              onRetry: () => manager.retryOrRefreshPack(pack),
              onDelete: () => _confirmDeletePack(context, ref, pack),
            )
          else
            RouteOfflineNotDownloadedBody(
              route: route,
              activeBasemap: mapState.activeBasemap,
              trailsAvailable: mapState.trailsAvailable,
              onDownload: () => _openDownloadSheet(context, ref, mapState),
            ),
          if (packsState.noticeMessage != null) ...[
            const SizedBox(height: 12),
            RidgeInlineBanner(
              message: packsState.noticeMessage!,
              tone: RidgeTone.info,
              actionLabel: 'Zamknij',
              onAction: manager.clearNotice,
            ),
          ],
          if (live == null && pack == null && !route.hasGeometry) ...[
            const SizedBox(height: 8),
            Text(
              'Pobieranie offline wymaga wczytanej geometrii śladu.',
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}
