import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/gps_track_filter.dart';
import '../../../shared/ui/ui.dart';

/// Glove-ready 2-segment GPS sampling preset selector (`Zbalansowany` / `Oszczędny`).
class RecordingPresetSelector extends StatelessWidget {
  const RecordingPresetSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final RecordingPreset selected;
  final ValueChanged<RecordingPreset> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (var i = 0; i < RecordingPreset.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: _PresetOption(
                  preset: RecordingPreset.values[i],
                  selected: selected == RecordingPreset.values[i],
                  tokens: tokens,
                  textTheme: textTheme,
                  onTap: () => onChanged(RecordingPreset.values[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PresetOption extends StatelessWidget {
  const _PresetOption({
    required this.preset,
    required this.selected,
    required this.tokens,
    required this.textTheme,
    required this.onTap,
  });

  final RecordingPreset preset;
  final bool selected;
  final RidgeTokens tokens;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: '${preset.polishLabel} ${preset.specLabel}',
      child: Material(
        color: selected ? tokens.accentSoft : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          side: BorderSide(
            color: selected
                ? tokens.accent.withValues(alpha: 0.55)
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    preset.polishLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? tokens.ink : tokens.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      preset.specLabel,
                      maxLines: 1,
                      style: tokens.telemetryStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: selected ? tokens.inkSecondary : tokens.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Glove-ready 48dp off-route distance alert threshold selector.
class OffRouteThresholdSelector extends StatelessWidget {
  const OffRouteThresholdSelector({
    super.key,
    required this.selectedMeters,
    required this.onChanged,
  });

  static const List<double> options = <double>[30, 45, 60, 80, 100];

  final double selectedMeters;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final meters in options)
          _ThresholdChip(
            meters: meters,
            selected: (selectedMeters - meters).abs() < 1.0,
            tokens: tokens,
            onTap: () => onChanged(meters),
          ),
      ],
    );
  }
}

class _ThresholdChip extends StatelessWidget {
  const _ThresholdChip({
    required this.meters,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final double meters;
  final bool selected;
  final RidgeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = '${meters.round()} m';
    return Semantics(
      button: true,
      selected: selected,
      label: 'Próg zejścia z trasy $label',
      child: Material(
        color: selected ? tokens.accentSoft : tokens.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          side: BorderSide(
            color: selected
                ? tokens.accent.withValues(alpha: 0.55)
                : tokens.line,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: tokens.telemetryStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? tokens.accent : tokens.inkSecondary,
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
