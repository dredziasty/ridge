import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/ui/ui.dart';
import '../../map/state/offline_pack_manager.dart';

/// Storage manager screen (`Profil -> Mapy offline`) listing downloaded per-route
/// corridor packs, total disk footprint, and refresh/retry/delete controls.
class OfflinePacksScreen extends ConsumerWidget {
  const OfflinePacksScreen({super.key});

  Future<void> _confirmDeletePack(
    BuildContext context,
    WidgetRef ref,
    OfflinePackRecord pack,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Usunąć pakiet offline?'),
        content: Text(
          'Kafelki korytarza dla „${pack.name}” (${pack.formattedSize}) zostaną usunięte z urządzenia.',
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

  String _readyCountLabel(int count) {
    if (count == 1) return '1 gotowy';
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return '$count gotowe';
    }
    return '$count gotowych';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(offlinePackManagerProvider);
    final manager = ref.read(offlinePackManagerProvider.notifier);
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Mapy offline')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RidgeTokens.spaceLg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RidgeSectionSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Zajęte miejsce',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: tokens.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    state.formattedTotalSize,
                                    style: tokens.telemetryStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            RidgeStatusPill(
                              label: _readyCountLabel(state.readyCount),
                              icon: Icons.offline_pin_outlined,
                              tone: state.readyCount > 0
                                  ? RidgeTone.success
                                  : RidgeTone.neutral,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RidgeSecondaryButton(
                          label: 'Wyczyść pamięć podręczną mapy',
                          icon: Icons.cleaning_services_outlined,
                          isLoading: state.isClearingCache,
                          fullWidth: true,
                          onPressed: manager.clearAmbientCache,
                        ),
                      ],
                    ),
                  ),
                  if (state.noticeMessage != null) ...[
                    const SizedBox(height: RidgeTokens.spaceMd),
                    RidgeInlineBanner(
                      message: state.noticeMessage!,
                      tone: RidgeTone.info,
                      actionLabel: 'Zamknij',
                      onAction: manager.clearNotice,
                    ),
                  ],
                  const SizedBox(height: RidgeTokens.spaceLg),
                  if (state.isLoading && state.packs.isEmpty) ...[
                    const RidgeSkeletonBox(
                      height: 108,
                      borderRadius: RidgeTokens.radiusLg,
                    ),
                    const SizedBox(height: 12),
                    const RidgeSkeletonBox(
                      height: 108,
                      borderRadius: RidgeTokens.radiusLg,
                    ),
                  ] else if (state.packs.isEmpty)
                    const RidgeEmptyState(
                      icon: Icons.offline_pin_outlined,
                      title: 'Brak pobranych pakietów',
                      description:
                          'Otwórz wybraną trasę w zakładce Trasy i wybierz „Pobierz offline”, aby zapisać jej korytarz mapowy bez dostępu do sieci.',
                    )
                  else ...[
                    for (var i = 0; i < state.packs.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _OfflinePackCard(
                        pack: state.packs[i],
                        liveDownload: state.packs[i].routeId != null
                            ? state.activeDownloadForRoute(
                                state.packs[i].routeId!,
                              )
                            : null,
                        onOpenRoute: state.packs[i].routeId != null
                            ? () => context.push(
                                AppRoutes.routeDetail(state.packs[i].routeId!),
                              )
                            : null,
                        onRefresh: () =>
                            manager.retryOrRefreshPack(state.packs[i]),
                        onCancel: state.packs[i].routeId != null
                            ? () => manager.cancelDownload(
                                state.packs[i].routeId!,
                              )
                            : null,
                        onDelete: () =>
                            _confirmDeletePack(context, ref, state.packs[i]),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflinePackCard extends StatelessWidget {
  const _OfflinePackCard({
    required this.pack,
    required this.liveDownload,
    required this.onOpenRoute,
    required this.onRefresh,
    required this.onCancel,
    required this.onDelete,
  });

  final OfflinePackRecord pack;
  final OfflineDownloadProgressState? liveDownload;
  final VoidCallback? onOpenRoute;
  final VoidCallback onRefresh;
  final VoidCallback? onCancel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final monoStyle = tokens.telemetryStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: tokens.inkSecondary,
    );
    final tone = switch (pack.status) {
      OfflinePackStatus.ready => RidgeTone.success,
      OfflinePackStatus.downloading => RidgeTone.accent,
      OfflinePackStatus.partial => RidgeTone.warning,
      OfflinePackStatus.failed => RidgeTone.danger,
    };

    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
        side: BorderSide(color: tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenRoute,
        child: Padding(
          padding: const EdgeInsets.all(RidgeTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      pack.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  RidgeStatusPill(
                    label: liveDownload != null
                        ? '${liveDownload!.percent}%'
                        : pack.status.polishLabel,
                    tone: tone,
                  ),
                  if (onOpenRoute != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: tokens.inkMuted,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.inkSecondary,
                  ),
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
              if (liveDownload != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: liveDownload!.progress > 0
                        ? liveDownload!.progress
                        : null,
                    minHeight: 6,
                    backgroundColor: tokens.elevated,
                    valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
                  ),
                ),
              ] else if (pack.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  pack.errorMessage!,
                  style: textTheme.bodySmall?.copyWith(color: tokens.danger),
                ),
              ],
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (liveDownload != null && onCancel != null)
                      Expanded(
                        child: RidgeSecondaryButton(
                          label: 'Anuluj',
                          icon: Icons.close_rounded,
                          fullWidth: true,
                          onPressed: liveDownload!.isCancelling
                              ? null
                              : onCancel,
                        ),
                      )
                    else
                      Expanded(
                        child: RidgeSecondaryButton(
                          label: pack.canRetry ? 'Ponów' : 'Odśwież',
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
          ),
        ),
      ),
    );
  }
}
