import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';

/// Single interactive bar column inside [ActivityBarChart] with explicit unit-labeled
/// tabular top figure (`>= 11px`) and `1.3x`-scalable bottom axis label.
class ActivityBarColumn extends StatelessWidget {
  const ActivityBarColumn({
    super.key,
    required this.bucket,
    required this.metric,
    required this.maxValue,
    required this.isSelected,
    required this.isDrillable,
    required this.labelReserve,
    required this.onTap,
  });

  final TimelineBucket bucket;
  final StatsMetric metric;
  final double maxValue;
  final bool isSelected;
  final bool isDrillable;
  final double labelReserve;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final val = bucket.valueFor(metric);
    final ratio = maxValue > 0 ? (val / maxValue).clamp(0.0, 1.0) : 0.0;
    final isPeak = val > 0 && val >= maxValue;
    final barColor = isSelected || isPeak
        ? tokens.accent
        : tokens.accent.withValues(alpha: 0.65);
    final topText = val > 0 ? _compactValue(val, metric) : '';

    return Semantics(
      button: true,
      label:
          '${bucket.label}: ${formatStatsKm(bucket.distanceKm)}, '
          '${formatStatsSignedAscent(bucket.ascentM)}, '
          '${formatStatsTripsCount(bucket.tripCount)}'
          '${isDrillable ? ', otwórz miesiące' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final usableH = (constraints.maxHeight - labelReserve)
                        .clamp(0.0, double.infinity);
                    final barH = val > 0
                        ? (usableH * ratio).clamp(6.0, usableH)
                        : 2.0;
                    return Align(
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (topText.isNotEmpty)
                            Text(
                              topText,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              style: tokens.telemetryStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: isSelected
                                    ? tokens.ink
                                    : tokens.inkMuted,
                              ),
                            ),
                          const SizedBox(height: 3),
                          Container(
                            height: barH,
                            constraints: const BoxConstraints(maxWidth: 32),
                            decoration: BoxDecoration(
                              color: val > 0 ? barColor : tokens.elevated,
                              borderRadius: val > 0
                                  ? const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    )
                                  : BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(
                bucket.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: tokens.telemetryStyle(
                  fontSize: 11,
                  fontWeight: isSelected || isPeak
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: isSelected || isPeak ? tokens.ink : tokens.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _compactValue(double val, StatsMetric m) {
    return switch (m) {
      StatsMetric.trips => '${val.round()}',
      StatsMetric.ascent =>
        val >= 1000
            ? '+${(val / 1000).toStringAsFixed(1)}k\u00A0m'
            : '+${val.round()}\u00A0m',
      StatsMetric.distance => '${val.round()}\u00A0km',
    };
  }
}
