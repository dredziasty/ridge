import 'package:material_ui/material_ui.dart';

/// Static color constants shared by Alpine Slate (dark) and Daylight High-Contrast (light).
abstract final class RidgePalette {
  // Alpine Slate (Dark) — inherited from apps/web/DESIGN.md
  static const Color darkCanvas = Color(0xFF0D1014);
  static const Color darkSurface = Color(0xFF151921);
  static const Color darkElevated = Color(0xFF1E2430);
  static const Color darkHover = Color(0xFF262E3D);
  static const Color darkInk = Color(0xFFF3F5F8);
  static const Color darkInkSecondary = Color(0xFFB4BCC8);
  static const Color darkInkMuted = Color(0xFF8E97A6);
  static const Color darkAccent = Color(0xFFF97316);
  static const Color darkOnAccent = Color(0xFF0D1014);
  static const Color darkDanger = Color(0xFFF87171);
  static const Color darkDangerSolid = Color(0xFFDC2626);
  static const Color darkWarning = Color(0xFFF59E0B);
  static const Color darkInfo = Color(0xFF38BDF8);
  static const Color darkSuccess = Color(0xFF22C55E);

  // Daylight High-Contrast (Light) — tuned for bright mountain sunlight (WCAG AA >= 4.5:1)
  static const Color lightCanvas = Color(0xFFF7F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFECEFF4);
  static const Color lightHover = Color(0xFFE0E5EE);
  static const Color lightInk = Color(0xFF11161F);
  static const Color lightInkSecondary = Color(0xFF3B4454);
  static const Color lightInkMuted = Color(0xFF556070);
  static const Color lightAccent = Color(0xFFB23808);
  static const Color lightOnAccent = Color(0xFFFFFFFF);
  static const Color lightDanger = Color(0xFFB91C1C);
  static const Color lightDangerSolid = Color(0xFFB91C1C);
  static const Color lightWarning = Color(0xFF92400E);
  static const Color lightInfo = Color(0xFF075985);
  static const Color lightSuccess = Color(0xFF166534);
}

/// Semantic design tokens attached to ThemeData for Ridge Mobile.
@immutable
class RidgeTokens extends ThemeExtension<RidgeTokens> {
  const RidgeTokens({
    required this.canvas,
    required this.surface,
    required this.elevated,
    required this.hover,
    required this.lineSubtle,
    required this.line,
    required this.lineStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.danger,
    required this.dangerSolid,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.success,
    required this.successSoft,
  });

  static const double radiusSm = 6;
  static const double radiusMd = 10;
  static const double radiusLg = 14;

  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;

  static const String sansFamily = 'Inter';
  static const String monoFamily = 'JetBrainsMono';

  final Color canvas;
  final Color surface;
  final Color elevated;
  final Color hover;
  final Color lineSubtle;
  final Color line;
  final Color lineStrong;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color danger;
  final Color dangerSolid;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final Color success;
  final Color successSoft;

  static const RidgeTokens dark = RidgeTokens(
    canvas: RidgePalette.darkCanvas,
    surface: RidgePalette.darkSurface,
    elevated: RidgePalette.darkElevated,
    hover: RidgePalette.darkHover,
    lineSubtle: Color(0x14FFFFFF),
    line: Color(0x24FFFFFF),
    lineStrong: Color(0x3DFFFFFF),
    ink: RidgePalette.darkInk,
    inkSecondary: RidgePalette.darkInkSecondary,
    inkMuted: RidgePalette.darkInkMuted,
    accent: RidgePalette.darkAccent,
    accentSoft: Color(0x29F97316),
    onAccent: RidgePalette.darkOnAccent,
    danger: RidgePalette.darkDanger,
    dangerSolid: RidgePalette.darkDangerSolid,
    dangerSoft: Color(0x29EF4444),
    warning: RidgePalette.darkWarning,
    warningSoft: Color(0x29F59E0B),
    info: RidgePalette.darkInfo,
    infoSoft: Color(0x2938BDF8),
    success: RidgePalette.darkSuccess,
    successSoft: Color(0x2922C55E),
  );

  static const RidgeTokens light = RidgeTokens(
    canvas: RidgePalette.lightCanvas,
    surface: RidgePalette.lightSurface,
    elevated: RidgePalette.lightElevated,
    hover: RidgePalette.lightHover,
    lineSubtle: Color(0x1411161F),
    line: Color(0x2411161F),
    lineStrong: Color(0x3D11161F),
    ink: RidgePalette.lightInk,
    inkSecondary: RidgePalette.lightInkSecondary,
    inkMuted: RidgePalette.lightInkMuted,
    accent: RidgePalette.lightAccent,
    accentSoft: Color(0x1AB23808),
    onAccent: RidgePalette.lightOnAccent,
    danger: RidgePalette.lightDanger,
    dangerSolid: RidgePalette.lightDangerSolid,
    dangerSoft: Color(0x18B91C1C),
    warning: RidgePalette.lightWarning,
    warningSoft: Color(0x1A92400E),
    info: RidgePalette.lightInfo,
    infoSoft: Color(0x18075985),
    success: RidgePalette.lightSuccess,
    successSoft: Color(0x18166534),
  );

  /// Monospace telemetry style enforcing JetBrains Mono with tabular numerals.
  TextStyle telemetryStyle({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double height = 1.3,
  }) {
    return TextStyle(
      fontFamily: monoFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color ?? ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  @override
  RidgeTokens copyWith({
    Color? canvas,
    Color? surface,
    Color? elevated,
    Color? hover,
    Color? lineSubtle,
    Color? line,
    Color? lineStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? danger,
    Color? dangerSolid,
    Color? dangerSoft,
    Color? warning,
    Color? warningSoft,
    Color? info,
    Color? infoSoft,
    Color? success,
    Color? successSoft,
  }) {
    return RidgeTokens(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      elevated: elevated ?? this.elevated,
      hover: hover ?? this.hover,
      lineSubtle: lineSubtle ?? this.lineSubtle,
      line: line ?? this.line,
      lineStrong: lineStrong ?? this.lineStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      danger: danger ?? this.danger,
      dangerSolid: dangerSolid ?? this.dangerSolid,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
    );
  }

  @override
  RidgeTokens lerp(ThemeExtension<RidgeTokens>? other, double t) {
    if (other is! RidgeTokens) return this;
    return RidgeTokens(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      hover: Color.lerp(hover, other.hover, t)!,
      lineSubtle: Color.lerp(lineSubtle, other.lineSubtle, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSolid: Color.lerp(dangerSolid, other.dangerSolid, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
    );
  }
}

extension RidgeTokensContext on BuildContext {
  RidgeTokens get ridgeTokens =>
      Theme.of(this).extension<RidgeTokens>() ?? RidgeTokens.dark;
}
