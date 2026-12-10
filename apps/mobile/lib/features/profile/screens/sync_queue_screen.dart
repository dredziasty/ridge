import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../photos/model/photo_models.dart';
import '../state/sync_queue_controller.dart';

/// Unified offline upload queue screen (`Profil -> Kolejka synchronizacji`) for
/// pending recorded routes and pending field/gallery photos.
class SyncQueueScreen extends ConsumerWidget {
  const SyncQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(syncQueueControllerProvider);
    final notifier = ref.read(syncQueueControllerProvider.notifier);
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Kolejka synchronizacji')),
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
                  Material(
                    color: tokens.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
                      side: BorderSide(color: tokens.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile(
                      value: state.wifiOnlyPhotos,
                      onChanged: notifier.setWifiOnlyPhotos,
                      title: Text(
                        'Wysyłaj zdjęcia tylko przez Wi-Fi',
                        style: textTheme.titleSmall,
                      ),
                      activeTrackColor: tokens.accent,
                      activeThumbColor: tokens.onAccent,
                    ),
                  ),
                  if (state.isWaitingForWifi) ...[
                    const SizedBox(height: RidgeTokens.spaceMd),
                    const RidgeInlineBanner(
                      message: 'Zdjęcia czekają na połączenie Wi-Fi.',
                      tone: RidgeTone.warning,
                    ),
                  ],
                  if (!state.isEmpty) ...[
                    const SizedBox(height: RidgeTokens.spaceMd),
                    RidgePrimaryButton(
                      label: state.isSyncing ? 'Wysyłanie…' : 'Wyślij teraz',
                      icon: Icons.cloud_upload_outlined,
                      isLoading: state.isSyncing,
                      onPressed: state.isSyncing ? null : notifier.syncAllNow,
                    ),
                  ],
                  const SizedBox(height: RidgeTokens.spaceLg),
                  if (state.isEmpty)
                    const RidgeEmptyState(
                      icon: Icons.cloud_done_outlined,
                      title: 'Kolejka jest pusta',
                      description:
                          'Zapisane offline trasy i zdjęcia pojawią się tutaj do czasu wysłania.',
                    )
                  else ...[
                    if (state.pendingRoutes.isNotEmpty) ...[
                      Text('Trasy', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      for (var i = 0; i < state.pendingRoutes.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _PendingRouteCard(
                          item: state.pendingRoutes[i],
                          onRetry: () =>
                              notifier.retryRoute(state.pendingRoutes[i].id),
                          onCancel: () =>
                              notifier.cancelRoute(state.pendingRoutes[i].id),
                        ),
                      ],
                    ],
                    if (state.pendingRoutes.isNotEmpty &&
                        state.pendingPhotos.isNotEmpty)
                      const SizedBox(height: RidgeTokens.spaceLg),
                    if (state.pendingPhotos.isNotEmpty) ...[
                      Text('Zdjęcia', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      for (var i = 0; i < state.pendingPhotos.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _PendingPhotoCard(
                          item: state.pendingPhotos[i],
                          onRetry: () =>
                              notifier.retryPhoto(state.pendingPhotos[i].id),
                          onCancel: () =>
                              notifier.cancelPhoto(state.pendingPhotos[i].id),
                        ),
                      ],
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

class _PendingRouteCard extends StatelessWidget {
  const _PendingRouteCard({
    required this.item,
    required this.onRetry,
    required this.onCancel,
  });

  final PendingRouteItem item;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return RidgeSectionSurface(
      padding: const EdgeInsets.all(RidgeTokens.spaceMd),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tokens.elevated,
              borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
              border: Border.all(color: tokens.lineSubtle),
            ),
            child: Icon(
              Icons.route_rounded,
              size: 20,
              color: tokens.inkSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.distanceKm.toStringAsFixed(2)} km',
                  style: tokens.telemetryStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.inkSecondary,
                  ),
                ),
                if (item.lastError != null && item.lastError!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.lastError!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(color: tokens.danger),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Ponów wysłanie',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: item.isUploading ? null : onRetry,
            icon: Icon(Icons.refresh_rounded, color: tokens.inkSecondary),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Usuń z kolejki',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: item.isUploading ? null : onCancel,
            icon: Icon(Icons.close_rounded, color: tokens.danger),
          ),
        ],
      ),
    );
  }
}

class _PendingPhotoCard extends StatelessWidget {
  const _PendingPhotoCard({
    required this.item,
    required this.onRetry,
    required this.onCancel,
  });

  final PendingPhotoUploadItem item;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final file = File(item.localFilePath);
    final isUploading = item.status == PendingPhotoStatus.uploading;
    final timeLabel = formatPhotoDateTime(item.takenAt);
    final subtitle = item.isWaitingForRoute
        ? 'Czeka na zapis trasy'
        : (timeLabel ?? 'W kolejce');

    return RidgeSectionSurface(
      padding: const EdgeInsets.all(RidgeTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: file.existsSync()
                      ? Image.file(file, fit: BoxFit.cover, cacheWidth: 120)
                      : ColoredBox(
                          color: tokens.elevated,
                          child: Icon(
                            Icons.photo_outlined,
                            size: 20,
                            color: tokens.inkMuted,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.originalFilename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkSecondary,
                      ),
                    ),
                    if (item.lastError != null &&
                        item.lastError!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.lastError!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.danger,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (!item.isWaitingForRoute) ...[
                IconButton(
                  tooltip: 'Ponów wysłanie',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: isUploading ? null : onRetry,
                  icon: Icon(Icons.refresh_rounded, color: tokens.inkSecondary),
                ),
                const SizedBox(width: 8),
              ],
              IconButton(
                tooltip: 'Usuń z kolejki',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: isUploading ? null : onCancel,
                icon: Icon(Icons.close_rounded, color: tokens.danger),
              ),
            ],
          ),
          if (isUploading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: item.uploadProgress,
                minHeight: 4,
                backgroundColor: tokens.elevated,
                valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
