import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';
import 'stats_metric_selector.dart';

/// Ranked tag breakdown with proportional accent bars, trip counts, km, and ascent.
class TagRankingList extends StatefulWidget {
  const TagRankingList({super.key, required this.tags});

  final List<TagStat> tags;

  @override
  State<TagRankingList> createState() => _TagRankingListState();
}

class _TagRankingListState extends State<TagRankingList> {
  StatsMetric _sortBy = StatsMetric.distance;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final sorted = sortTagStats(widget.tags, _sortBy);

    var maxVal = 0.0;
    for (final t in sorted) {
      final v = t.valueFor(_sortBy);
      if (v > maxVal) maxVal = v;
    }

    return RidgeSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tagi', style: textTheme.titleMedium),
          if (sorted.length > 1) ...[
            const SizedBox(height: 12),
            StatsMetricSelector(
              selected: _sortBy,
              onChanged: (next) => setState(() => _sortBy = next),
            ),
          ],
          const SizedBox(height: 14),
          if (sorted.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Brak tagów na trasach.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < sorted.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  _TagRankingRow(
                    item: sorted[i],
                    sortBy: _sortBy,
                    ratio: maxVal > 0
                        ? (sorted[i].valueFor(_sortBy) / maxVal).clamp(0.0, 1.0)
                        : 0.0,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _TagRankingRow extends StatelessWidget {
  const _TagRankingRow({
    required this.item,
    required this.sortBy,
    required this.ratio,
  });

  final TagStat item;
  final StatsMetric sortBy;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final fillRatio = item.valueFor(sortBy) > 0 ? math.max(0.03, ratio) : 0.0;

    final textScaler = MediaQuery.textScalerOf(context);
    final stackTelemetry = textScaler.scale(12) > 14.5;
    final telemetryRow = Wrap(
      spacing: 8,
      runSpacing: 2,
      children: [
        Text(
          formatStatsKm(item.distanceKm),
          style: tokens.telemetryStyle(
            fontSize: 12,
            fontWeight: sortBy == StatsMetric.distance
                ? FontWeight.w600
                : FontWeight.w500,
            color: sortBy == StatsMetric.distance
                ? tokens.ink
                : tokens.inkSecondary,
          ),
        ),
        Text(
          formatStatsSignedAscent(item.ascentM),
          style: tokens.telemetryStyle(
            fontSize: 12,
            fontWeight: sortBy == StatsMetric.ascent
                ? FontWeight.w600
                : FontWeight.w500,
            color: sortBy == StatsMetric.ascent ? tokens.ink : tokens.inkMuted,
          ),
        ),
      ],
    );

    final labelHeader = Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          item.tag,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleSmall,
        ),
        Text(
          formatStatsTripsCount(item.tripCount),
          style: tokens.telemetryStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: tokens.inkMuted,
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stackTelemetry) ...[
          labelHeader,
          const SizedBox(height: 3),
          telemetryRow,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: labelHeader),
              const SizedBox(width: 8),
              telemetryRow,
            ],
          ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: tokens.elevated),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fillRatio,
                  child: ColoredBox(
                    color: tokens.accent.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
