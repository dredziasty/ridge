import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/widgets/map_search_pill.dart';
import '../model/recording_models.dart';

/// 56x56 dp glove-ready frosted map trigger button to start background GPS recording.
class RecordingStartButton extends StatelessWidget {
  const RecordingStartButton({
    super.key,
    required this.onPressed,
    this.onLongPress,
  });

  final VoidCallback onPressed;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: 'Nagraj ślad GPS',
      child: Semantics(
        button: true,
        label: 'Nagraj ślad GPS',
        child: FrostedHudFrame(
          radius: RidgeTokens.radiusMd,
          fillColor: tokens.surface.withValues(
            alpha: disableAnimations ? 0.96 : 0.84,
          ),
          borderColor: tokens.line,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onPressed,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Center(
                  child: Icon(
                    Icons.fiber_manual_record_rounded,
                    size: 24,
                    color: tokens.dangerSolid,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact floating cockpit showing live elapsed time, distance, and Pause/Resume/Stop
/// controls (56 dp height) during standalone or concurrent navigate+record hikes.
class RecordingCockpit extends StatelessWidget {
  const RecordingCockpit({
    super.key,
    required this.state,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  final RecordingState state;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isPaused = state.isPaused;
    final dotColor = isPaused ? tokens.warning : tokens.dangerSolid;

    return Semantics(
      container: true,
      label: isPaused ? 'Nagrywanie wstrzymane' : 'Aktywne nagrywanie GPS',
      child: FrostedHudFrame(
        radius: RidgeTokens.radiusMd,
        fillColor: tokens.surface.withValues(
          alpha: disableAnimations ? 0.96 : 0.88,
        ),
        borderColor: isPaused
            ? tokens.warning.withValues(alpha: 0.5)
            : tokens.line,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatElapsedHms(state.elapsedSec),
                          maxLines: 1,
                          style: tokens.telemetryStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: tokens.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${state.distanceKm.toStringAsFixed(2)} km',
                              style: tokens.telemetryStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: tokens.inkSecondary,
                              ),
                            ),
                            if (state.ascentM >= 5) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.north_east_rounded,
                                size: 11,
                                color: tokens.inkMuted,
                              ),
                              const SizedBox(width: 1),
                              Text(
                                '${state.ascentM.round()} m',
                                style: tokens.telemetryStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: tokens.inkMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: isPaused ? onResume : onPause,
                  tooltip: isPaused
                      ? 'Wznów nagrywanie'
                      : 'Wstrzymaj nagrywanie',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 24,
                    color: isPaused ? tokens.accent : tokens.ink,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: onStop,
                  tooltip: 'Zakończ nagrywanie',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.stop_rounded,
                    size: 24,
                    color: tokens.dangerSolid,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
