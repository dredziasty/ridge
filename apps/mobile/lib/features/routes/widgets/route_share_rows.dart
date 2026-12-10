import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';

/// Two-segment permission picker (`Edycja` / `Podgląd`) matching `ThemeSelectorCard`.
class RouteSharePermissionToggle extends StatelessWidget {
  const RouteSharePermissionToggle({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final RouteSharePermission value;
  final bool enabled;
  final ValueChanged<RouteSharePermission> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final perm in RouteSharePermission.values)
              Expanded(
                child: Material(
                  color: value == perm ? tokens.accentSoft : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    side: value == perm
                        ? BorderSide(
                            color: tokens.accent.withValues(alpha: 0.5),
                          )
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    onTap: enabled ? () => onChanged(perm) : null,
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Center(
                        child: Text(
                          perm.polishLabel,
                          style: textTheme.labelMedium?.copyWith(
                            color: value == perm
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
    );
  }
}

/// Shared member row with role toggle button and 48x48dp revoke action.
class RouteShareMemberRow extends StatelessWidget {
  const RouteShareMemberRow({
    super.key,
    required this.entry,
    required this.enabled,
    required this.onPermissionChanged,
    required this.onRemove,
  });

  final RouteShare entry;
  final bool enabled;
  final ValueChanged<RouteSharePermission> onPermissionChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final nextPerm = entry.permission == RouteSharePermission.editor
        ? RouteSharePermission.viewer
        : RouteSharePermission.editor;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.effectiveName, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  '@${entry.username}',
                  style: tokens.telemetryStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: tokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: enabled ? () => onPermissionChanged(nextPerm) : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              backgroundColor: tokens.surface,
              foregroundColor: tokens.accent,
              side: BorderSide(color: tokens.line),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.permission.polishLabel,
                  style: textTheme.labelMedium?.copyWith(color: tokens.accent),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.swap_horiz_rounded,
                  size: 16,
                  color: tokens.inkMuted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Cofnij dostęp',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: enabled ? onRemove : null,
            icon: Icon(Icons.person_remove_outlined, color: tokens.danger),
          ),
        ],
      ),
    );
  }
}
