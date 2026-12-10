import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../../map/widgets/map_search_pill.dart';
import '../model/navigation_models.dart';

/// Compact high-contrast frosted telemetry strip anchored at the top of `MapScreen`
/// during active follow-route navigation.
class NavHudBar extends StatelessWidget {
  const NavHudBar({
    super.key,
    required this.progress,
    required this.isWakeLockEnabled,
    required this.onToggleWakeLock,
    required this.onStopNavigation,
  });

  final NavProgress progress;
  final bool isWakeLockEnabled;
  final VoidCallback onToggleWakeLock;
  final VoidCallback onStopNavigation;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final remainingLabel = progress.isArrived ? 'U celu' : 'Pozostało';
    final remainingValue = progress.isArrived
        ? '0 m'
        : _formatDistance(progress.distanceRemainingM);
    final ascentValue = '${progress.remainingAscentM.round()} m';
    final timeValue = progress.isArrived
        ? '0 min'
        : formatDuration(progress.estimatedRemainingMinutes);
    final etaLabel = progress.isArrived
        ? 'Koniec'
        : 'ETA ${formatClockHm(progress.eta)}';

    return Semantics(
      container: true,
      label: 'Panel nawigacji po trasie',
      child: FrostedHudFrame(
        radius: RidgeTokens.radiusLg,
        fillColor: tokens.surface.withValues(
          alpha: disableAnimations ? 0.96 : 0.88,
        ),
        borderColor: tokens.line,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: _NavMetricColumn(
                      value: remainingValue,
                      label: remainingLabel,
                      emphasizeValue: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _NavMetricColumn(
                      value: ascentValue,
                      label: 'Podejście',
                      leadingIcon: Icons.north_east_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _NavMetricColumn(
                      value: timeValue,
                      label: etaLabel,
                      monospaceLabel: true,
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    onPressed: onToggleWakeLock,
                    tooltip: isWakeLockEnabled
                        ? 'Wyłącz podtrzymanie ekranu'
                        : 'Nie wygaszaj ekranu',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      isWakeLockEnabled
                          ? Icons.aod_rounded
                          : Icons.aod_outlined,
                      size: 21,
                      color: isWakeLockEnabled
                          ? tokens.accent
                          : tokens.inkSecondary,
                    ),
                  ),
                  IconButton(
                    onPressed: onStopNavigation,
                    tooltip: 'Zakończ nawigację',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 22,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
              if (!progress.hasGpsFix) ...[
                const SizedBox(height: 4),
                Text(
                  'Szukanie sygnału GPS…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NavMetricColumn extends StatelessWidget {
  const _NavMetricColumn({
    required this.value,
    required this.label,
    this.leadingIcon,
    this.emphasizeValue = false,
    this.monospaceLabel = false,
  });

  final String value;
  final String label;
  final IconData? leadingIcon;
  final bool emphasizeValue;
  final bool monospaceLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 13, color: tokens.inkSecondary),
                const SizedBox(width: 2),
              ],
              Text(
                value,
                maxLines: 1,
                style: tokens.telemetryStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: emphasizeValue ? tokens.ink : tokens.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: monospaceLabel
              ? tokens.telemetryStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: tokens.inkMuted,
                )
              : textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: tokens.inkMuted,
                ),
        ),
      ],
    );
  }
}

String _formatDistance(double meters) {
  if (meters < 1000.0) {
    return '${meters.round()} m';
  }
  return '${(meters / 1000.0).toStringAsFixed(1)} km';
}
