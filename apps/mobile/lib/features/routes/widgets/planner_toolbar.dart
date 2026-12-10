import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../state/route_planner_controller.dart';
import 'planner_widgets.dart';

export 'planner_widgets.dart' show PlannerStartButton;

/// Compact docked planning bar on `MapScreen` with live tabular distance/ascent/time/GOT,
/// optional expandable elevation preview, Undo/Reverse/Clear/Close controls, and Save CTA.
class PlannerToolbar extends StatefulWidget {
  const PlannerToolbar({
    super.key,
    required this.state,
    required this.onUndo,
    required this.onReverse,
    required this.onClear,
    required this.onClose,
    required this.onSave,
  });

  final RoutePlannerState state;
  final VoidCallback onUndo;
  final VoidCallback onReverse;
  final VoidCallback onClear;
  final VoidCallback onClose;
  final VoidCallback onSave;

  @override
  State<PlannerToolbar> createState() => _PlannerToolbarState();
}

class _PlannerToolbarState extends State<PlannerToolbar> {
  bool _showProfile = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final state = widget.state;
    final stats = state.elevationStats;
    final profile = state.elevationProfile;
    final hasProfile = profile != null && profile.length >= 2;

    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(RidgeTokens.radiusLg),
        ),
        side: BorderSide(color: tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.isRouting)
              LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: tokens.elevated,
                valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTelemetryHeader(
                    tokens,
                    textTheme,
                    state,
                    stats,
                    hasProfile: hasProfile,
                  ),
                  if (_showProfile && hasProfile) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 76,
                      child: CustomPaint(
                        painter: MiniElevationPainter(
                          profile: profile,
                          lineColor: tokens.accent,
                          fillColor: tokens.accentSoft,
                          gridColor: tokens.lineSubtle,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _PlannerIconButton(
                                icon: Icons.undo_rounded,
                                tooltip: 'Cofnij punkt',
                                onPressed: state.canUndo ? widget.onUndo : null,
                              ),
                              const SizedBox(width: 8),
                              _PlannerIconButton(
                                icon: Icons.swap_horiz_rounded,
                                tooltip: 'Odwróć kierunek',
                                onPressed: state.canReverse
                                    ? widget.onReverse
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              _PlannerIconButton(
                                icon: Icons.delete_outline_rounded,
                                tooltip: 'Wyczyść trasę',
                                onPressed: state.canClear
                                    ? widget.onClear
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RidgePrimaryButton(
                        label: 'Zapisz',
                        fullWidth: false,
                        onPressed: state.canSave ? widget.onSave : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryHeader(
    RidgeTokens tokens,
    TextTheme textTheme,
    RoutePlannerState state,
    ElevationStats? stats, {
    required bool hasProfile,
  }) {
    final mono = tokens.telemetryStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: tokens.ink,
    );
    final muted = tokens.telemetryStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: tokens.inkSecondary,
    );

    return Row(
      children: [
        Expanded(
          child: state.waypoints.length < 2
              ? Text(
                  state.waypoints.isEmpty
                      ? 'Dotknij mapę, aby dodać punkt'
                      : 'Dodaj kolejny punkt',
                  style: textTheme.bodyMedium?.copyWith(
                    color: tokens.inkSecondary,
                  ),
                )
              : Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${state.distanceKm.toStringAsFixed(2)} km',
                      style: mono,
                    ),
                    if (stats != null) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.north_east_rounded,
                            size: 13,
                            color: tokens.inkMuted,
                          ),
                          const SizedBox(width: 2),
                          Text('${stats.ascentM.round()}\u00A0m', style: muted),
                        ],
                      ),
                      Text(
                        formatDuration(stats.estimatedMinutes),
                        style: muted,
                      ),
                      Text('${stats.gotPoints}\u00A0GOT', style: muted),
                    ],
                  ],
                ),
        ),
        if (hasProfile) ...[
          const SizedBox(width: 8),
          _PlannerIconButton(
            icon: Icons.show_chart_rounded,
            tooltip: _showProfile ? 'Ukryj profil' : 'Pokaż profil',
            active: _showProfile,
            onPressed: () => setState(() => _showProfile = !_showProfile),
          ),
        ],
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Zamknij planowanie',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: widget.onClose,
          icon: Icon(Icons.close_rounded, color: tokens.inkSecondary),
        ),
      ],
    );
  }
}

class _PlannerIconButton extends StatelessWidget {
  const _PlannerIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final enabled = onPressed != null;
    final bg = active ? tokens.accentSoft : tokens.elevated;
    final fg = active
        ? tokens.accent
        : (enabled ? tokens.ink : tokens.inkMuted.withValues(alpha: 0.45));

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          side: BorderSide(
            color: active
                ? tokens.accent.withValues(alpha: 0.45)
                : tokens.lineSubtle,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, size: 20, color: fg),
          ),
        ),
      ),
    );
  }
}
