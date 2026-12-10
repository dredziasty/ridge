import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/model/offline_pack_models.dart';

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
        if (live.downloadedBytes > 0) ...[
          const SizedBox(height: 8),
          Text(
            formatBytesPolish(live.downloadedBytes),
            style: tokens.telemetryStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: tokens.inkSecondary,
            ),
          ),
        ],
        const SizedBox(height: 12),
        RidgeSecondaryButton(
          label: live.isCancelling ? 'Anulowanie…' : 'Anuluj',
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
              TextSpan(text: pack.formattedSize, style: monoStyle),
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
              pack.errorMessage ?? 'Pobieranie mapy offline zostało przerwane.',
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
