import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/model/offline_pack_models.dart';
import '../model/route_models.dart';
import 'route_thumbnail.dart';

/// Scannable route list item following "The Alpine Instrument" flat tonal surface rules.
class RouteCard extends StatelessWidget {
  const RouteCard({super.key, required this.route, required this.onTap});

  final RouteSummary route;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final hasMetadataRow =
        route.photoCount > 0 ||
        route.isOfflineReady ||
        route.isShared ||
        route.tags.isNotEmpty;

    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        side: BorderSide(color: isDark ? tokens.lineSubtle : tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(RidgeTokens.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  RouteThumbnail(thumbnailPath: route.thumbnailPath),
                  const SizedBox(width: RidgeTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          route.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        RouteTelemetryStrip(
                          distanceLabel: route.formattedDistance,
                          ascentLabel: route.formattedAscent,
                          trailingLabel: route.formattedTripDate,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: tokens.inkMuted,
                  ),
                ],
              ),
              if (hasMetadataRow) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (route.isOfflineReady)
                      _RouteMetaBadge(
                        label: 'Offline',
                        trailingTelemetry:
                            route.offlinePackSizeBytes != null &&
                                route.offlinePackSizeBytes! > 0
                            ? formatBytesPolish(route.offlinePackSizeBytes!)
                            : null,
                        icon: Icons.offline_pin_outlined,
                        tone: RidgeTone.success,
                      ),
                    if (route.photoCount > 0)
                      _RouteMetaBadge(
                        label: '${route.photoCount}',
                        icon: Icons.photo_camera_outlined,
                        tone: RidgeTone.info,
                        monospace: true,
                      ),
                    if (route.accessRole != RouteAccessRole.owner)
                      _RouteMetaBadge(
                        label: route.accessRole == RouteAccessRole.viewer
                            ? '${route.effectiveOwnerLabel} · podgląd'
                            : route.effectiveOwnerLabel,
                        icon: Icons.group_outlined,
                        tone: RidgeTone.info,
                      )
                    else if (route.sharedWithCount > 0)
                      _RouteMetaBadge(
                        label: 'Wspólna (${route.sharedWithCount})',
                        icon: Icons.group_outlined,
                        tone: RidgeTone.info,
                      ),
                    for (final tag in route.tags.take(3))
                      _RouteMetaBadge(label: tag, tone: RidgeTone.neutral),
                    if (route.tags.length > 3)
                      _RouteMetaBadge(
                        label: '+${route.tags.length - 3}',
                        tone: RidgeTone.neutral,
                        monospace: true,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Wrapping tabular telemetry strip with a drawn ascent icon (no Unicode glyph icons).
class RouteTelemetryStrip extends StatelessWidget {
  const RouteTelemetryStrip({
    super.key,
    required this.distanceLabel,
    this.ascentLabel,
    this.trailingLabel,
    this.fontSize = 12,
  });

  final String distanceLabel;
  final String? ascentLabel;
  final String? trailingLabel;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final style = tokens.telemetryStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      color: tokens.inkSecondary,
    );
    final sepStyle = style.copyWith(color: tokens.inkMuted);

    return Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(distanceLabel, style: style),
        if (ascentLabel != null) ...[
          Text('·', style: sepStyle),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.north_east_rounded,
                size: fontSize + 1,
                color: tokens.inkMuted,
              ),
              const SizedBox(width: 2),
              Text(ascentLabel!, style: style),
            ],
          ),
        ],
        if (trailingLabel != null) ...[
          Text('·', style: sepStyle),
          Text(trailingLabel!, style: style),
        ],
      ],
    );
  }
}

class _RouteMetaBadge extends StatelessWidget {
  const _RouteMetaBadge({
    required this.label,
    required this.tone,
    this.icon,
    this.monospace = false,
    this.trailingTelemetry,
  });

  final String label;
  final RidgeTone tone;
  final IconData? icon;
  final bool monospace;
  final String? trailingTelemetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final (Color ink, Color wash, Color border) = switch (tone) {
      RidgeTone.neutral => (
        tokens.inkSecondary,
        tokens.elevated,
        tokens.lineSubtle,
      ),
      RidgeTone.accent => (
        tokens.accent,
        tokens.accentSoft,
        tokens.accent.withValues(alpha: 0.35),
      ),
      RidgeTone.info => (
        tokens.info,
        tokens.infoSoft,
        tokens.info.withValues(alpha: 0.35),
      ),
      RidgeTone.success => (
        tokens.success,
        tokens.successSoft,
        tokens.success.withValues(alpha: 0.35),
      ),
      RidgeTone.warning => (
        tokens.warning,
        tokens.warningSoft,
        tokens.warning.withValues(alpha: 0.35),
      ),
      RidgeTone.danger => (
        tokens.danger,
        tokens.dangerSoft,
        tokens.danger.withValues(alpha: 0.35),
      ),
    };

    final textStyle = monospace
        ? tokens.telemetryStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: ink,
          )
        : Theme.of(context).textTheme.labelSmall?.copyWith(color: ink);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: wash,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
        border: Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: ink),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: trailingTelemetry != null
                  ? Text.rich(
                      TextSpan(
                        style: Theme.of(
                          context,
                        ).textTheme.labelSmall?.copyWith(color: ink),
                        children: [
                          TextSpan(text: '$label · '),
                          TextSpan(
                            text: trailingTelemetry,
                            style: tokens.telemetryStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textStyle,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tonal skeleton card shown on initial empty load before SQLite or network responds.
class RouteCardSkeleton extends StatelessWidget {
  const RouteCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.line),
      ),
      child: const Padding(
        padding: EdgeInsets.all(RidgeTokens.spaceMd),
        child: Row(
          children: [
            RidgeSkeletonBox(height: 48, width: 48),
            SizedBox(width: RidgeTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RidgeSkeletonBox(height: 15, width: 180),
                  SizedBox(height: 8),
                  RidgeSkeletonBox(height: 12, width: 120),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
