import 'package:material_ui/material_ui.dart';

import '../model/stats_models.dart';

/// Unified Material 3 3-segment metric switcher (`Dystans` / `Podejście` / `Wycieczki`)
/// sharing the exact `SegmentedButton` grammar and `>= 48dp` touch floor with `StatsFilterBar`.
class StatsMetricSelector extends StatelessWidget {
  const StatsMetricSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final StatsMetric selected;
  final ValueChanged<StatsMetric> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SegmentedButton<StatsMetric>(
      showSelectedIcon: false,
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 6),
        ),
      ),
      segments: [
        for (final metric in StatsMetric.values)
          ButtonSegment<StatsMetric>(
            value: metric,
            label: Text(
              metric.polishLabel,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: <StatsMetric>{selected},
      onSelectionChanged: (next) {
        if (next.isNotEmpty) onChanged(next.first);
      },
    );
  }
}
