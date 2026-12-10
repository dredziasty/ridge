import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';

/// Hairline-divided Alpine Instrument KPI strip and quiet metadata chips for `RouteDetailScreen`.
class RouteKpiGrid extends StatelessWidget {
  const RouteKpiGrid({
    super.key,
    required this.route,
    required this.elevationStats,
  });

  final SavedRoute route;
  final ElevationStats? elevationStats;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final summary = route.summary;
    final stats = elevationStats;

    final ascentValue = stats != null
        ? formatAscentM(stats.ascentM)
        : (summary.ascentM != null ? formatAscentM(summary.ascentM!) : '—');
    final descentValue = stats != null ? formatAscentM(stats.descentM) : '—';
    final durationValue = stats != null
        ? formatDuration(stats.estimatedMinutes)
        : '—';
    final gotValue = stats != null ? '${stats.gotPoints} pkt' : '—';
    final sixthLabel = stats != null ? 'Wysokość' : 'Data wycieczki';
    final sixthValue = stats != null
        ? '${stats.minElevM.round()}–${stats.maxElevM.round()} m'
        : (summary.formattedTripDate ?? '—');

    final items = <_KpiCellData>[
      _KpiCellData(
        label: 'Dystans',
        value: summary.formattedDistance,
        icon: Icons.straighten_rounded,
      ),
      _KpiCellData(
        label: 'Podejście',
        value: ascentValue,
        icon: Icons.north_east_rounded,
      ),
      _KpiCellData(
        label: 'Zejście',
        value: descentValue,
        icon: Icons.south_east_rounded,
      ),
      _KpiCellData(
        label: 'Czas marszu',
        value: durationValue,
        icon: Icons.schedule_outlined,
      ),
      _KpiCellData(
        label: 'Punkty GOT',
        value: gotValue,
        icon: Icons.military_tech_outlined,
      ),
      _KpiCellData(
        label: sixthLabel,
        value: sixthValue,
        icon: stats != null
            ? Icons.terrain_outlined
            : Icons.calendar_today_outlined,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
            border: Border.all(color: tokens.line),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(RidgeTokens.radiusLg - 1),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 500 ? 3 : 2;
                final rows = (items.length / columns).ceil();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var r = 0; r < rows; r++) ...[
                      if (r > 0) Divider(height: 1, color: tokens.lineSubtle),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var c = 0; c < columns; c++) ...[
                              if (c > 0)
                                VerticalDivider(
                                  width: 1,
                                  color: tokens.lineSubtle,
                                ),
                              Expanded(
                                child: (r * columns + c) < items.length
                                    ? _KpiCell(data: items[r * columns + c])
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        if (_hasBadges(summary)) ...[
          const SizedBox(height: RidgeTokens.spaceMd),
          _RouteDetailBadges(summary: summary),
        ],
      ],
    );
  }

  bool _hasBadges(RouteSummary s) {
    return s.formattedTripDate != null ||
        s.accessRole != RouteAccessRole.owner ||
        s.sharedWithCount > 0 ||
        s.plannedForPrint ||
        s.excludeFromStats ||
        s.tags.isNotEmpty;
  }
}

class _KpiCellData {
  const _KpiCellData({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;
}

class _KpiCell extends StatelessWidget {
  const _KpiCell({required this.data});

  final _KpiCellData data;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 14, color: tokens.inkMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.telemetryStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            data.label,
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _RouteDetailBadges extends StatelessWidget {
  const _RouteDetailBadges({required this.summary});

  final RouteSummary summary;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (summary.formattedTripDate != null)
          RidgeStatusPill(
            label: summary.formattedTripDate!,
            icon: Icons.calendar_today_outlined,
            tone: RidgeTone.neutral,
          ),
        if (summary.accessRole != RouteAccessRole.owner)
          RidgeStatusPill(
            label: summary.accessRole == RouteAccessRole.viewer
                ? '${summary.effectiveOwnerLabel} · podgląd'
                : '${summary.effectiveOwnerLabel} · edycja',
            icon: Icons.group_outlined,
            tone: RidgeTone.info,
          )
        else if (summary.sharedWithCount > 0)
          RidgeStatusPill(
            label: 'Wspólna (${summary.sharedWithCount})',
            icon: Icons.group_outlined,
            tone: RidgeTone.info,
          ),
        if (summary.plannedForPrint)
          const RidgeStatusPill(
            label: 'Do wydruku',
            icon: Icons.print_outlined,
            tone: RidgeTone.warning,
          ),
        if (summary.excludeFromStats)
          const RidgeStatusPill(
            label: 'Poza statystykami',
            icon: Icons.visibility_off_outlined,
            tone: RidgeTone.neutral,
          ),
        for (final tag in summary.tags)
          RidgeStatusPill(
            label: tag,
            icon: Icons.sell_outlined,
            tone: RidgeTone.neutral,
          ),
      ],
    );
  }
}
