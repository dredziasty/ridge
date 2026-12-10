import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/gps_track_filter.dart';
import '../../../shared/ui/ui.dart';

/// Compact 3-cell hairline-divided telemetry strip for recorded hike summaries.
class TrackSummaryStrip extends StatelessWidget {
  const TrackSummaryStrip({
    super.key,
    required this.distanceKm,
    required this.elapsedSec,
    required this.ascentM,
  });

  final double distanceKm;
  final int elapsedSec;
  final double ascentM;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    Widget cell(String value, String label, {IconData? icon}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 13, color: tokens.inkSecondary),
                      const SizedBox(width: 2),
                    ],
                    Text(
                      value,
                      style: tokens.telemetryStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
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
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            ],
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell('${distanceKm.toStringAsFixed(2)} km', 'Dystans'),
            VerticalDivider(width: 1, thickness: 1, color: tokens.lineSubtle),
            cell(formatElapsedHms(elapsedSec), 'Czas'),
            VerticalDivider(width: 1, thickness: 1, color: tokens.lineSubtle),
            cell(
              '${ascentM.round()} m',
              'Podejście',
              icon: Icons.north_east_rounded,
            ),
          ],
        ),
      ),
    );
  }
}
