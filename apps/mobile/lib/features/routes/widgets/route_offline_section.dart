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

    Widget content;
    if (live == null && pack == null) {
      final enabled = route.hasGeometry;
      content = Material(
        color: tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
          side: BorderSide(color: tokens.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled
              ? () => _openDownloadSheet(context, ref, mapState)
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.download_for_offline_outlined,
                    size: 22,
                    color: enabled ? tokens.inkSecondary : tokens.inkMuted,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Pobierz mapę offline',
                      style: textTheme.titleSmall?.copyWith(
                        color: enabled ? tokens.ink : tokens.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: tokens.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      content = RidgeSectionSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Mapa offline', style: textTheme.titleMedium),
                ),
                if (live != null)
                  RidgeStatusPill(
                    label: '${live.percent}%',
                    icon: Icons.downloading_rounded,
                    tone: RidgeTone.accent,
                  )
                else if (pack != null && pack.isReady)
                  const RidgeStatusPill(
                    label: 'Gotowa',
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
              ),
          ],
        ),
      );
    }

    if (packsState.noticeMessage == null) return content;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        content,
        const SizedBox(height: 10),
        RidgeInlineBanner(
          message: packsState.noticeMessage!,
          tone: RidgeTone.info,
          actionLabel: 'Zamknij',
          onAction: manager.clearNotice,
        ),
      ],
    );
  }
}
