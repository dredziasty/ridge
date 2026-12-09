import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

class ThemeSelectorCard extends StatelessWidget {
  const ThemeSelectorCard({
    super.key,
    required this.selectedMode,
    required this.onChanged,
  });

  final ThemeMode selectedMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return RidgeSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Motyw', style: textTheme.titleMedium),
          const SizedBox(height: RidgeTokens.spaceMd),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: tokens.elevated,
              borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
              border: Border.all(color: tokens.lineSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ThemeSegment(
                    label: 'Ciemny',
                    icon: Icons.dark_mode_outlined,
                    selected: selectedMode == ThemeMode.dark,
                    onTap: () => onChanged(ThemeMode.dark),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ThemeSegment(
                    label: 'Jasny',
                    icon: Icons.wb_sunny_outlined,
                    selected: selectedMode == ThemeMode.light,
                    onTap: () => onChanged(ThemeMode.light),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ThemeSegment(
                    label: 'System',
                    icon: Icons.brightness_auto_outlined,
                    selected: selectedMode == ThemeMode.system,
                    onTap: () => onChanged(ThemeMode.system),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeSegment extends StatelessWidget {
  const _ThemeSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      selected: selected,
      button: true,
      label: label,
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: selected ? tokens.accent : tokens.inkSecondary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: selected ? tokens.ink : tokens.inkSecondary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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
