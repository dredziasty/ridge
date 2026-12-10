import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';

/// Hairline-divided 2x2 (4-col on tablets) tabular monospace KPI grid matching
/// `RouteKpiGrid` and `apps/web` `/dashboard` totals — zero nested cards or eyebrows.
class StatsKpiGrid extends StatelessWidget {
  const StatsKpiGrid({super.key, required this.totals, required this.scope});

  final StatsTotals totals;
  final StatsScope scope;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;

    final tripsSub = scope == StatsScope.all && totals.sharedCount > 0
        ? <String>[
            '${formatStatsInteger(totals.ownedCount)}\u00A0własnych',
            '${formatStatsInteger(totals.sharedCount)}\u00A0wspólnych',
          ]
        : const <String>[];

    final distanceSub = totals.tripCount > 1
        ? <String>[
            'śr.\u00A0${formatStatsKm(totals.avgDistanceKm).replaceAll(' ', '\u00A0')}',
          ]
        : const <String>[];

    final ascentSub = <String>[
      if (totals.avgAscentM != null && totals.tripCount > 1)
        'śr.\u00A0${formatStatsSignedAscent(totals.avgAscentM!).replaceAll(' ', '\u00A0')}',
      if (totals.totalDescentM > 0)
        formatStatsSignedDescent(
          totals.totalDescentM,
        ).replaceAll(' ', '\u00A0'),
    ];

    final gotSub = totals.totalEstimatedMinutes > 0
        ? <String>['~${formatStatsDuration(totals.totalEstimatedMinutes)}']
        : const <String>[];

    final cells = <_StatsKpiCellData>[
      _StatsKpiCellData(
        label: 'Wycieczki',
        value: formatStatsInteger(totals.tripCount),
        sublabelItems: tripsSub,
        icon: Icons.explore_outlined,
      ),
      _StatsKpiCellData(
        label: 'Dystans',
        value: formatStatsKm(totals.totalDistanceKm),
        sublabelItems: distanceSub,
        icon: Icons.straighten_rounded,
      ),
      _StatsKpiCellData(
        label: 'Podejście',
        value: formatStatsSignedAscent(totals.totalAscentM),
        sublabelItems: ascentSub,
        icon: Icons.north_east_rounded,
      ),
      _StatsKpiCellData(
        label: 'Punkty GOT',
        value: '${formatStatsInteger(totals.totalGotPoints)} pkt',
        sublabelItems: gotSub,
        icon: Icons.military_tech_outlined,
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
        border: Border.all(color: tokens.line),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusLg - 1),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 640 ? 4 : 2;
            final rows = (cells.length / columns).ceil();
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
                            VerticalDivider(width: 1, color: tokens.lineSubtle),
                          Expanded(
                            child: _StatsKpiCell(data: cells[r * columns + c]),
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
    );
  }
}

class _StatsKpiCellData {
  const _StatsKpiCellData({
    required this.label,
    required this.value,
    required this.icon,
    this.sublabelItems = const <String>[],
  });

  final String label;
  final String value;
  final IconData icon;
  final List<String> sublabelItems;
}

class _StatsKpiCell extends StatelessWidget {
  const _StatsKpiCell({required this.data});

  final _StatsKpiCellData data;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              data.value,
              maxLines: 1,
              style: tokens.telemetryStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: tokens.ink,
              ),
            ),
          ),
          if (data.sublabelItems.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                for (final part in data.sublabelItems)
                  Text(
                    part,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.telemetryStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: tokens.inkMuted,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
