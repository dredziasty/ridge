import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../model/navigation_models.dart';

/// Compact live or split-scrubbing header readout for [LiveElevationSheet].
class LiveElevationHeader extends StatelessWidget {
  const LiveElevationHeader({
    super.key,
    required this.routeName,
    required this.progress,
    required this.scrubPreview,
  });

  final String routeName;
  final NavProgress progress;
  final ScrubPreview? scrubPreview;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    if (scrubPreview != null) {
      return _buildScrubReadout(tokens, textTheme, scrubPreview!);
    }

    final nextPoi = progress.nextPoi;
    final doneKm = (progress.distanceDoneM / 1000.0).toStringAsFixed(1);
    final totalKm = (progress.totalDistanceM / 1000.0).toStringAsFixed(1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          nextPoi?.place.name ?? routeName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleSmall,
        ),
        const SizedBox(height: 2),
        if (nextPoi != null)
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                nextPoi.distanceAheadM < 1000
                    ? '${nextPoi.distanceAheadM.round()} m'
                    : '${(nextPoi.distanceAheadM / 1000.0).toStringAsFixed(1)} km',
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  color: tokens.inkSecondary,
                ),
              ),
              _MutedDot(color: tokens.inkMuted),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.north_east_rounded,
                    size: 12,
                    color: tokens.inkMuted,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${nextPoi.ascentAheadM.round()} m',
                    style: tokens.telemetryStyle(
                      fontSize: 12,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
              _MutedDot(color: tokens.inkMuted),
              Text(
                formatDuration(nextPoi.estimatedMinutesAhead),
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          )
        else
          Text(
            '$doneKm / $totalKm km',
            style: tokens.telemetryStyle(fontSize: 12, color: tokens.inkMuted),
          ),
      ],
    );
  }

  Widget _buildScrubReadout(
    RidgeTokens tokens,
    TextTheme textTheme,
    ScrubPreview sp,
  ) {
    final heading = sp.snappedPoi != null
        ? '${sp.snappedPoi!.name} · ${sp.targetElevationM.round()} m'
        : '${(sp.targetDistanceM / 1000.0).toStringAsFixed(1)} km · ${sp.targetElevationM.round()} m';
    final deltaAbsKm = (sp.deltaDistanceM.abs() / 1000.0).toStringAsFixed(1);
    final deltaText = sp.isAhead ? '+$deltaAbsKm km' : '−$deltaAbsKm km';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleSmall?.copyWith(color: tokens.accent),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              deltaText,
              style: tokens.telemetryStyle(fontSize: 12, color: tokens.ink),
            ),
            if (sp.isAhead) ...[
              _MutedDot(color: tokens.inkMuted),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.north_east_rounded,
                    size: 12,
                    color: tokens.inkSecondary,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${sp.deltaAscentM.round()} m',
                    style: tokens.telemetryStyle(
                      fontSize: 12,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
              _MutedDot(color: tokens.inkMuted),
              Text(
                '${formatDuration(sp.estimatedMinutes)} · ${formatClockHm(sp.eta)}',
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  color: tokens.inkMuted,
                ),
              ),
            ] else ...[
              _MutedDot(color: tokens.inkMuted),
              Text(
                'Przebyty odcinek',
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _MutedDot extends StatelessWidget {
  const _MutedDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text('·', style: TextStyle(fontSize: 12, color: color)),
    );
  }
}
