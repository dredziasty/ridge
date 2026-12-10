import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/widgets/map_search_pill.dart';
import '../model/navigation_models.dart';

/// Exception-only high-contrast off-route warning banner with directional return arrow
/// and tabular distance back to the nearest trail point.
class OffRouteBanner extends StatelessWidget {
  const OffRouteBanner({
    super.key,
    required this.offRoute,
    this.userHeadingDegrees,
    required this.onToggleMute,
    this.onTapFocusReturn,
  });

  final OffRouteState offRoute;
  final double? userHeadingDegrees;
  final VoidCallback onToggleMute;
  final VoidCallback? onTapFocusReturn;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    // Point relative to current compass heading when available, otherwise north-up.
    final arrowDegrees = userHeadingDegrees != null
        ? (offRoute.returnBearingDegrees - userHeadingDegrees!)
        : offRoute.returnBearingDegrees;
    final distanceMeters = offRoute.distanceMeters.round();
    final distanceLabel = distanceMeters >= 1000
        ? '${(offRoute.distanceMeters / 1000.0).toStringAsFixed(1)} km do szlaku'
        : '$distanceMeters m do szlaku';

    return Semantics(
      liveRegion: true,
      label: 'Poza trasą, $distanceLabel',
      child: FrostedHudFrame(
        radius: RidgeTokens.radiusMd,
        fillColor: tokens.dangerSolid,
        borderColor: Colors.white.withValues(alpha: 0.24),
        enableBlur: false,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTapFocusReturn,
            borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Transform.rotate(
                          angle: arrowDegrees * math.pi / 180.0,
                          child: const Icon(
                            Icons.navigation_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Poza trasą',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            distanceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.telemetryStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onToggleMute,
                      tooltip: offRoute.isAlertMuted
                          ? 'Włącz wibracje poza trasą'
                          : 'Wycisz wibracje poza trasą',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        offRoute.isAlertMuted
                            ? Icons.notifications_off_rounded
                            : Icons.notifications_active_outlined,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
