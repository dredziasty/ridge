import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';
import 'activity_bar_column.dart';
import 'stats_metric_selector.dart';

/// Interactive yearly / monthly hiking activity bar chart.
/// Tapping a year bar drills into its monthly breakdown; tapping a month inspects its totals.
class ActivityBarChart extends StatefulWidget {
  const ActivityBarChart({
    super.key,
    required this.buckets,
    required this.granularity,
    required this.selectedYear,
    required this.undatedCount,
    this.onSelectYear,
    this.onClearYear,
  });

  final List<TimelineBucket> buckets;
  final TimelineGranularity granularity;
  final int? selectedYear;
  final int undatedCount;
  final ValueChanged<int>? onSelectYear;
  final VoidCallback? onClearYear;

  @override
  State<ActivityBarChart> createState() => _ActivityBarChartState();
}

class _ActivityBarChartState extends State<ActivityBarChart> {
  StatsMetric _metric = StatsMetric.distance;
  String? _selectedKey;

  @override
  void didUpdateWidget(ActivityBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedYear != widget.selectedYear ||
        oldWidget.granularity != widget.granularity) {
      _selectedKey = null;
    }
  }

  void _handleTapBucket(TimelineBucket bucket) {
    if (widget.granularity == TimelineGranularity.year &&
        widget.onSelectYear != null) {
      final parsedYear = int.tryParse(bucket.key);
      if (parsedYear != null) {
        widget.onSelectYear!(parsedYear);
        return;
      }
    }
    setState(() {
      _selectedKey = _selectedKey == bucket.key ? null : bucket.key;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final buckets = widget.buckets;
    final hasAnyData = buckets.any((b) => b.tripCount > 0);
    final isMonthly =
        widget.granularity == TimelineGranularity.month &&
        widget.selectedYear != null;

    var maxVal = 0.0;
    for (final b in buckets) {
      final v = b.valueFor(_metric);
      if (v > maxVal) maxVal = v;
    }

    TimelineBucket? inspected;
    if (_selectedKey != null) {
      for (final b in buckets) {
        if (b.key == _selectedKey) {
          inspected = b;
          break;
        }
      }
    }

    return RidgeSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isMonthly
                          ? 'Aktywność · ${widget.selectedYear}'
                          : 'Aktywność',
                      style: textTheme.titleMedium,
                    ),
                    if (!isMonthly && widget.undatedCount > 0)
                      Text(
                        '${widget.undatedCount} bez daty',
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
              if (isMonthly && widget.onClearYear != null)
                TextButton.icon(
                  onPressed: widget.onClearYear,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    foregroundColor: tokens.accent,
                    textStyle: textTheme.labelMedium,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('Wszystkie lata'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          StatsMetricSelector(
            selected: _metric,
            onChanged: (next) => setState(() => _metric = next),
          ),
          if (inspected != null) ...[
            const SizedBox(height: 10),
            _InspectedBucketStrip(bucket: inspected),
          ],
          const SizedBox(height: 14),
          if (!hasAnyData)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Brak wycieczek z datą.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            )
          else
            _ChartPlotArea(
              buckets: buckets,
              metric: _metric,
              maxVal: maxVal,
              selectedKey: _selectedKey,
              isDrillable:
                  widget.granularity == TimelineGranularity.year &&
                  widget.onSelectYear != null,
              onTapBucket: _handleTapBucket,
            ),
        ],
      ),
    );
  }
}

class _InspectedBucketStrip extends StatelessWidget {
  const _InspectedBucketStrip({required this.bucket});

  final TimelineBucket bucket;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final mono = tokens.telemetryStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: tokens.inkSecondary,
    );
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          bucket.label,
          style: tokens.telemetryStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: tokens.ink,
          ),
        ),
        Text(formatStatsKm(bucket.distanceKm), style: mono),
        Text(formatStatsSignedAscent(bucket.ascentM), style: mono),
        Text(
          formatStatsTripsCount(bucket.tripCount),
          style: mono.copyWith(color: tokens.inkMuted),
        ),
      ],
    );
  }
}

class _ChartPlotArea extends StatelessWidget {
  const _ChartPlotArea({
    required this.buckets,
    required this.metric,
    required this.maxVal,
    required this.selectedKey,
    required this.isDrillable,
    required this.onTapBucket,
  });

  final List<TimelineBucket> buckets;
  final StatsMetric metric;
  final double maxVal;
  final String? selectedKey;
  final bool isDrillable;
  final ValueChanged<TimelineBucket> onTapBucket;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final scaledLabel = MediaQuery.textScalerOf(context).scale(11.0);
    final bottomLabelHeight = (scaledLabel * 1.35 + 4).ceilToDouble();
    final chartHeight = 140.0 + bottomLabelHeight * 2;
    final scrollable = buckets.length > 5;
    final columnWidth = (scaledLabel * 5.2).clamp(54.0, 74.0);

    return SizedBox(
      height: chartHeight,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: bottomLabelHeight + 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Divider(height: 1, color: tokens.lineSubtle),
                Divider(height: 1, color: tokens.lineSubtle),
                Divider(height: 1, color: tokens.line),
              ],
            ),
          ),
          if (scrollable)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final bucket in buckets)
                    SizedBox(
                      width: columnWidth,
                      child: ActivityBarColumn(
                        bucket: bucket,
                        metric: metric,
                        maxValue: maxVal,
                        isSelected: selectedKey == bucket.key,
                        isDrillable: isDrillable,
                        labelReserve: bottomLabelHeight + 4,
                        onTap: () => onTapBucket(bucket),
                      ),
                    ),
                ],
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final bucket in buckets)
                  Expanded(
                    child: ActivityBarColumn(
                      bucket: bucket,
                      metric: metric,
                      maxValue: maxVal,
                      isSelected: selectedKey == bucket.key,
                      isDrillable: isDrillable,
                      labelReserve: bottomLabelHeight + 4,
                      onTap: () => onTapBucket(bucket),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
