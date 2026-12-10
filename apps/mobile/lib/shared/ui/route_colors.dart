import 'package:material_ui/material_ui.dart';

import 'ridge_tokens.dart';

/// Single curated cartographic route color option shared identically with Ridge Web.
@immutable
class RouteColorPreset {
  const RouteColorPreset({
    required this.hex,
    required this.polishLabel,
    required this.color,
  });

  final String hex;
  final String polishLabel;
  final Color color;
}

/// Curated cartographic route palette and hex helpers shared across map, charts, and thumbnails.
abstract final class RouteColors {
  static const String defaultPlanningHex = '#ec4899';
  static const String defaultDisplayHex = '#f97316';

  static const Color defaultPlanningColor = Color(0xFFEC4899);
  static const Color defaultDisplayColor = Color(0xFFF97316);

  static const List<RouteColorPreset> presets = <RouteColorPreset>[
    RouteColorPreset(
      hex: '#f97316',
      polishLabel: 'Pomarańcz szlakowy',
      color: Color(0xFFF97316),
    ),
    RouteColorPreset(
      hex: '#ec4899',
      polishLabel: 'Magenta',
      color: Color(0xFFEC4899),
    ),
    RouteColorPreset(
      hex: '#0ea5e9',
      polishLabel: 'Błękit lodowcowy',
      color: Color(0xFF0EA5E9),
    ),
    RouteColorPreset(
      hex: '#a855f7',
      polishLabel: 'Fiolet graniowy',
      color: Color(0xFFA855F7),
    ),
    RouteColorPreset(
      hex: '#14b8a6',
      polishLabel: 'Morski turkus',
      color: Color(0xFF14B8A6),
    ),
    RouteColorPreset(
      hex: '#ef4444',
      polishLabel: 'Karmazyn',
      color: Color(0xFFEF4444),
    ),
    RouteColorPreset(
      hex: '#f59e0b',
      polishLabel: 'Bursztyn',
      color: Color(0xFFF59E0B),
    ),
  ];

  static final RegExp _hexRe = RegExp(r'^#[0-9a-fA-F]{6}$');

  /// Normalizes a `#rrggbb` hex string to lowercase or returns [fallback].
  static String sanitizeHex(String? raw, {required String fallback}) {
    final trimmed = raw?.trim() ?? '';
    if (_hexRe.hasMatch(trimmed)) {
      return trimmed.toLowerCase();
    }
    return fallback;
  }

  /// Parses a validated `#rrggbb` hex string into a [Color].
  static Color parseColor(String? raw, {required String fallback}) {
    final clean = sanitizeHex(raw, fallback: fallback);
    final rgb = int.parse(clean.substring(1), radix: 16);
    return Color(0xFF000000 | rgb);
  }

  /// Returns the Polish preset name for [hex], or its uppercase `#RRGGBB` code if custom.
  static String labelForHex(String hex) {
    final normalized = hex.trim().toLowerCase();
    for (final preset in presets) {
      if (preset.hex == normalized) return preset.polishLabel;
    }
    return normalized.toUpperCase();
  }

  /// Ensures route strokes on Daylight light-mode cards stay crisp (`>= 3:1` graphical contrast)
  /// while preserving exact hex fidelity on dark surfaces and MapLibre casings.
  static Color adaptForChartSurface(Color color, {required bool isDark}) {
    if (isDark) return color;
    if (color.computeLuminance() <= 0.30) return color;
    final hsl = HSLColor.fromColor(color);
    final darkened = hsl.withLightness(hsl.lightness.clamp(0.0, 0.40));
    return darkened.toColor();
  }
}

/// Glove-ready 48x48 dp circular route color swatch row honoring Material 3 semantics.
class RouteColorSwatches extends StatelessWidget {
  const RouteColorSwatches({
    super.key,
    required this.selectedHex,
    required this.onChanged,
  });

  final String selectedHex;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final normalized = selectedHex.trim().toLowerCase();
    final isPreset = RouteColors.presets.any((p) => p.hex == normalized);
    final customPreset = !isPreset
        ? RouteColorPreset(
            hex: normalized,
            polishLabel: 'Własny (${normalized.toUpperCase()})',
            color: RouteColors.parseColor(
              normalized,
              fallback: RouteColors.defaultDisplayHex,
            ),
          )
        : null;

    final options = <RouteColorPreset>[...RouteColors.presets, ?customPreset];

    return Wrap(
      spacing: 2,
      runSpacing: 2,
      children: [
        for (final preset in options)
          _RouteColorDot(
            preset: preset,
            selected: preset.hex == normalized,
            tokens: tokens,
            onTap: () => onChanged(preset.hex),
          ),
      ],
    );
  }
}

class _RouteColorDot extends StatelessWidget {
  const _RouteColorDot({
    required this.preset,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final RouteColorPreset preset;
  final bool selected;
  final RidgeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: preset.polishLabel,
      child: Semantics(
        button: true,
        selected: selected,
        label: preset.polishLabel,
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: onTap,
            radius: 24,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 140),
                  width: selected ? 32 : 28,
                  height: selected ? 32 : 28,
                  padding: EdgeInsets.all(selected ? 2.5 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: selected
                        ? Border.all(color: tokens.ink, width: 2.0)
                        : null,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: preset.color,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.lineStrong, width: 1.0),
                    ),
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

/// Reusable dual swatch section for synced planning and display route colors.
class RouteColorPickerSection extends StatelessWidget {
  const RouteColorPickerSection({
    super.key,
    required this.planningHex,
    required this.displayHex,
    required this.onPlanningChanged,
    required this.onDisplayChanged,
  });

  final String planningHex;
  final String displayHex;
  final ValueChanged<String> onPlanningChanged;
  final ValueChanged<String> onDisplayChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ColorGroupHeader(
          title: 'Planowanie',
          colorHex: planningHex,
          tokens: tokens,
          textTheme: textTheme,
        ),
        const SizedBox(height: 2),
        RouteColorSwatches(
          selectedHex: planningHex,
          onChanged: onPlanningChanged,
        ),
        const SizedBox(height: 10),
        _ColorGroupHeader(
          title: 'Wyświetlanie',
          colorHex: displayHex,
          tokens: tokens,
          textTheme: textTheme,
        ),
        const SizedBox(height: 2),
        RouteColorSwatches(
          selectedHex: displayHex,
          onChanged: onDisplayChanged,
        ),
      ],
    );
  }
}

class _ColorGroupHeader extends StatelessWidget {
  const _ColorGroupHeader({
    required this.title,
    required this.colorHex,
    required this.tokens,
    required this.textTheme,
  });

  final String title;
  final String colorHex;
  final RidgeTokens tokens;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: textTheme.labelMedium?.copyWith(color: tokens.inkSecondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            RouteColors.labelForHex(colorHex),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        ),
      ],
    );
  }
}
