import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';

/// Opens a concise modal sheet listing `"Wszystkie lata"` + available trip years.
/// Returns `null` when dismissed, `-1` for all years, or the chosen year integer.
Future<int?> pickStatsYearSheet(
  BuildContext context, {
  required List<int> years,
  required int? selectedYear,
}) {
  final tokens = context.ridgeTokens;
  final textTheme = Theme.of(context).textTheme;
  return showModalBottomSheet<int?>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => RidgeBottomSheetShell(
      title: 'Zakres lat',
      maxHeightFactor: 0.6,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        children: [
          _YearOptionRow(
            label: 'Wszystkie lata',
            selected: selectedYear == null,
            monospace: false,
            tokens: tokens,
            textTheme: textTheme,
            onTap: () => Navigator.of(sheetCtx).pop(-1),
          ),
          for (final y in years)
            _YearOptionRow(
              label: '$y',
              selected: selectedYear == y,
              monospace: true,
              tokens: tokens,
              textTheme: textTheme,
              onTap: () => Navigator.of(sheetCtx).pop(y),
            ),
        ],
      ),
    ),
  );
}

/// Compact scope `SegmentedButton` + year picker row for `StatsScreen`.
class StatsFilterBar extends StatelessWidget {
  const StatsFilterBar({
    super.key,
    required this.showScope,
    required this.showYear,
    required this.scope,
    required this.selectedYear,
    required this.onSelectScope,
    required this.onTapYear,
  });

  final bool showScope;
  final bool showYear;
  final StatsScope scope;
  final int? selectedYear;
  final ValueChanged<StatsScope> onSelectScope;
  final VoidCallback onTapYear;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showScope)
          SegmentedButton<StatsScope>(
            showSelectedIcon: false,
            style: ButtonStyle(
              textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
            segments: [
              for (final s in StatsScope.values)
                ButtonSegment<StatsScope>(
                  value: s,
                  label: Text(
                    s.polishLabel,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            selected: <StatsScope>{scope},
            onSelectionChanged: (set) {
              if (set.isNotEmpty) onSelectScope(set.first);
            },
          ),
        if (showYear)
          Material(
            color: tokens.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
              side: BorderSide(
                color: selectedYear != null
                    ? tokens.accent.withValues(alpha: 0.5)
                    : tokens.line,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTapYear,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: selectedYear != null
                            ? tokens.accent
                            : tokens.inkMuted,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        selectedYear != null
                            ? '$selectedYear'
                            : 'Wszystkie lata',
                        style: selectedYear != null
                            ? tokens.telemetryStyle(
                                fontSize: 13,
                                color: tokens.accent,
                              )
                            : textTheme.labelMedium?.copyWith(
                                color: tokens.ink,
                              ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: tokens.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _YearOptionRow extends StatelessWidget {
  const _YearOptionRow({
    required this.label,
    required this.selected,
    required this.monospace,
    required this.tokens,
    required this.textTheme,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool monospace;
  final RidgeTokens tokens;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: monospace
                      ? tokens.telemetryStyle(
                          fontSize: 14,
                          color: selected ? tokens.accent : tokens.ink,
                        )
                      : textTheme.titleSmall?.copyWith(
                          color: selected ? tokens.accent : tokens.ink,
                        ),
                ),
              ),
              if (selected)
                Icon(Icons.check_rounded, size: 20, color: tokens.accent),
            ],
          ),
        ),
      ),
    );
  }
}
