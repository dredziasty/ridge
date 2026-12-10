import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';

/// Tappable personal records section navigating straight to `RouteDetailScreen`.
/// Uses clean divider-free row spacing with concentric ripples matching `RouteActionsSection`.
class RecordsList extends StatelessWidget {
  const RecordsList({
    super.key,
    required this.records,
    required this.onOpenRoute,
  });

  final RouteRecords records;
  final ValueChanged<String> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final entries = <_RecordEntry>[
      _RecordEntry(
        icon: Icons.straighten_rounded,
        label: 'Najdłuższa trasa',
        record: records.longestDistance,
        formattedValue: records.longestDistance != null
            ? formatStatsKm(records.longestDistance!.value)
            : '—',
      ),
      _RecordEntry(
        icon: Icons.north_east_rounded,
        label: 'Największe podejście',
        record: records.biggestAscent,
        formattedValue: records.biggestAscent != null
            ? formatStatsSignedAscent(records.biggestAscent!.value)
            : '—',
      ),
      _RecordEntry(
        icon: Icons.terrain_outlined,
        label: 'Najwyższy punkt',
        record: records.highestElevation,
        formattedValue: records.highestElevation != null
            ? '${formatStatsMeters(records.highestElevation!.value)} n.p.m.'
            : '—',
      ),
      _RecordEntry(
        icon: Icons.local_fire_department_outlined,
        label: 'Największa stromość',
        record: records.steepestClimb,
        formattedValue: records.steepestClimb != null
            ? '${formatStatsInteger(records.steepestClimb!.value)} m/km'
            : '—',
      ),
    ];

    return RidgeSectionSurface(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Rekordy', style: textTheme.titleMedium),
          const SizedBox(height: 10),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: RidgeTokens.spaceXs),
            _RecordRow(entry: entries[i], onOpenRoute: onOpenRoute),
          ],
        ],
      ),
    );
  }
}

class _RecordEntry {
  const _RecordEntry({
    required this.icon,
    required this.label,
    required this.record,
    required this.formattedValue,
  });

  final IconData icon;
  final String label;
  final RouteRecord? record;
  final String formattedValue;
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.entry, required this.onOpenRoute});

  final _RecordEntry entry;
  final ValueChanged<String> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final rec = entry.record;
    final formattedDate = formatStatsDate(rec?.tripDate);

    final textScaler = MediaQuery.textScalerOf(context);
    final stackValueBelow = textScaler.scale(14) > 16.5;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: rec != null ? () => onOpenRoute(rec.routeId) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              children: [
                Icon(
                  entry.icon,
                  size: 18,
                  color: rec != null ? tokens.accent : tokens.inkMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rec?.routeName ?? 'Brak danych',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: rec != null ? tokens.ink : tokens.inkMuted,
                        ),
                      ),
                      if (stackValueBelow) ...[
                        const SizedBox(height: 4),
                        Text(
                          entry.formattedValue,
                          style: tokens.telemetryStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: rec != null ? tokens.ink : tokens.inkMuted,
                          ),
                        ),
                      ],
                      if (formattedDate != null)
                        Text(
                          formattedDate,
                          style: tokens.telemetryStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: tokens.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!stackValueBelow) ...[
                  const SizedBox(width: 10),
                  Text(
                    entry.formattedValue,
                    maxLines: 1,
                    style: tokens.telemetryStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: rec != null ? tokens.ink : tokens.inkMuted,
                    ),
                  ),
                ],
                if (rec != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: tokens.inkMuted,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
