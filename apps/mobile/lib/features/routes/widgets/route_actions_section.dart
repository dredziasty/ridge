import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';

/// Role-aware grouped route actions (`owner` / `editor` / `viewer`) mirroring Ridge Web's simplicity.
class RouteActionsSection extends StatelessWidget {
  const RouteActionsSection({
    super.key,
    required this.route,
    required this.isMutating,
    required this.onEditMeta,
    required this.onManageShares,
    required this.onCopyRoute,
    this.onExportGpx,
    required this.onDeleteRoute,
    required this.onLeaveSharedRoute,
  });

  final SavedRoute route;
  final bool isMutating;
  final VoidCallback onEditMeta;
  final VoidCallback onManageShares;
  final VoidCallback onCopyRoute;
  final VoidCallback? onExportGpx;
  final VoidCallback onDeleteRoute;
  final VoidCallback onLeaveSharedRoute;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final isOwner = route.isOwner;
    final canEdit = route.canEdit;

    final rows = <Widget>[
      _ActionRow(
        icon: canEdit ? Icons.edit_outlined : Icons.tune_rounded,
        title: canEdit ? 'Edytuj szczegóły' : 'Ustawienia i statystyki',
        enabled: !isMutating,
        onTap: onEditMeta,
      ),
      if (isOwner)
        _ActionRow(
          icon: Icons.group_add_outlined,
          title: 'Udostępnij',
          badge: route.summary.sharedWithCount > 0
              ? '${route.summary.sharedWithCount}'
              : null,
          enabled: !isMutating,
          onTap: onManageShares,
        ),
      _ActionRow(
        icon: Icons.copy_outlined,
        title: 'Kopiuj trasę',
        enabled: !isMutating,
        onTap: onCopyRoute,
      ),
      if (onExportGpx != null && route.hasGeometry)
        _ActionRow(
          icon: Icons.share_outlined,
          title: 'Eksportuj GPX',
          enabled: !isMutating,
          onTap: onExportGpx!,
        ),
      if (isOwner)
        _ActionRow(
          icon: Icons.delete_outline_rounded,
          title: 'Usuń trasę',
          danger: true,
          enabled: !isMutating,
          onTap: onDeleteRoute,
        )
      else
        _ActionRow(
          icon: Icons.exit_to_app_rounded,
          title: 'Opuść trasę',
          danger: true,
          enabled: !isMutating,
          onTap: onLeaveSharedRoute,
        ),
    ];

    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
        side: BorderSide(color: tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(RidgeTokens.spaceXs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: RidgeTokens.spaceXs),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.enabled,
    required this.onTap,
    this.badge,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? badge;
  final bool enabled;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final fg = danger ? tokens.danger : tokens.ink;
    final iconColor = danger ? tokens.danger : tokens.inkSecondary;

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(color: fg),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.infoSoft,
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    border: Border.all(
                      color: tokens.info.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    child: Text(
                      badge!,
                      style: tokens.telemetryStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: tokens.info,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: danger
                    ? tokens.danger.withValues(alpha: 0.7)
                    : tokens.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
