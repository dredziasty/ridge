import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';

/// Role-aware grouped management actions (`owner` / `editor` / `viewer`) for `RouteDetailScreen`.
class RouteActionsSection extends StatelessWidget {
  const RouteActionsSection({
    super.key,
    required this.route,
    required this.isMutating,
    required this.onEditMeta,
    required this.onManageShares,
    required this.onCopyRoute,
    required this.onDeleteRoute,
    required this.onLeaveSharedRoute,
  });

  final SavedRoute route;
  final bool isMutating;
  final VoidCallback onEditMeta;
  final VoidCallback onManageShares;
  final VoidCallback onCopyRoute;
  final VoidCallback onDeleteRoute;
  final VoidCallback onLeaveSharedRoute;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isOwner = route.isOwner;
    final canEdit = route.canEdit;

    final rows = <Widget>[
      _ActionRow(
        icon: canEdit ? Icons.edit_outlined : Icons.tune_rounded,
        title: canEdit ? 'Edytuj szczegóły' : 'Ustawienia i statystyki',
        subtitle: canEdit
            ? 'Nazwa, data wycieczki, tagi, wykluczenie ze statystyk'
            : 'Wyklucz trasę ze swoich statystyk',
        enabled: !isMutating,
        onTap: onEditMeta,
      ),
      if (isOwner)
        _ActionRow(
          icon: Icons.group_add_outlined,
          title: 'Udostępnij trasę',
          subtitle: route.summary.sharedWithCount > 0
              ? 'Udostępniona osobom: ${route.summary.sharedWithCount}'
              : 'Zaproś towarzyszy wędrówki (podgląd lub edycja)',
          enabled: !isMutating,
          onTap: onManageShares,
        ),
      _ActionRow(
        icon: Icons.copy_outlined,
        title: 'Utwórz kopię',
        subtitle: 'Zapisz osobną kopię tej trasy na swoim koncie',
        enabled: !isMutating,
        onTap: onCopyRoute,
      ),
      if (isOwner)
        _ActionRow(
          icon: Icons.delete_outline_rounded,
          title: 'Usuń trasę',
          subtitle: 'Trwale usuwa trasę i jej udostępnienia z serwera',
          danger: true,
          enabled: !isMutating,
          onTap: onDeleteRoute,
        )
      else
        _ActionRow(
          icon: Icons.exit_to_app_rounded,
          title: 'Opuść trasę',
          subtitle: 'Usuwa tę udostępnioną trasę z Twojej listy',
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Text('Zarządzanie trasą', style: textTheme.titleMedium),
          ),
          Divider(height: 1, color: tokens.lineSubtle),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 56, color: tokens.lineSubtle),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(color: fg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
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
