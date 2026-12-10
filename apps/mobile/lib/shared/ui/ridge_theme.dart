import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ridge_tokens.dart';

/// Material 3 themes for Ridge Mobile ("The Alpine Instrument").
///
/// Dynamic Color is intentionally disabled so Ridge brand accents and PTTK/OSM
/// hiking trail colors keep exact semantic contrast across all devices.
abstract final class RidgeTheme {
  static ThemeData dark() =>
      _build(brightness: Brightness.dark, tokens: RidgeTokens.dark);

  static ThemeData light() =>
      _build(brightness: Brightness.light, tokens: RidgeTokens.light);

  static SystemUiOverlayStyle systemOverlayStyle(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required RidgeTokens tokens,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.accent,
      onPrimary: tokens.onAccent,
      primaryContainer: tokens.accentSoft,
      onPrimaryContainer: tokens.accent,
      secondary: tokens.elevated,
      onSecondary: tokens.ink,
      secondaryContainer: tokens.accentSoft,
      onSecondaryContainer: tokens.accent,
      tertiary: tokens.info,
      onTertiary: isDark ? RidgePalette.darkCanvas : Colors.white,
      tertiaryContainer: tokens.infoSoft,
      onTertiaryContainer: tokens.info,
      error: tokens.danger,
      onError: isDark ? RidgePalette.darkCanvas : Colors.white,
      errorContainer: tokens.dangerSoft,
      onErrorContainer: tokens.danger,
      surface: tokens.surface,
      onSurface: tokens.ink,
      onSurfaceVariant: tokens.inkSecondary,
      surfaceContainerLowest: tokens.canvas,
      surfaceContainerLow: tokens.surface,
      surfaceContainer: tokens.surface,
      surfaceContainerHigh: tokens.elevated,
      surfaceContainerHighest: tokens.hover,
      outline: tokens.line,
      outlineVariant: tokens.lineSubtle,
      shadow: Colors.black,
      scrim: Colors.black54,
      inverseSurface: isDark
          ? RidgePalette.lightSurface
          : RidgePalette.darkSurface,
      onInverseSurface: isDark ? RidgePalette.lightInk : RidgePalette.darkInk,
      inversePrimary: isDark
          ? RidgePalette.lightAccent
          : RidgePalette.darkAccent,
    );

    final textTheme = _buildTextTheme(tokens);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      fontFamily: RidgeTokens.sansFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: tokens.canvas,
      dividerColor: tokens.lineSubtle,
      extensions: [tokens],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surface,
        foregroundColor: tokens.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: systemOverlayStyle(brightness),
        titleTextStyle: textTheme.titleLarge,
        shape: Border(bottom: BorderSide(color: tokens.lineSubtle)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? tokens.accent : tokens.inkMuted,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected ? tokens.accent : tokens.inkMuted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        useIndicator: false,
        indicatorColor: Colors.transparent,
        labelType: NavigationRailLabelType.all,
        selectedIconTheme: IconThemeData(color: tokens.accent, size: 24),
        unselectedIconTheme: IconThemeData(color: tokens.inkMuted, size: 24),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: tokens.accent,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: tokens.inkMuted,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
          side: BorderSide(color: tokens.line),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
          side: BorderSide(color: tokens.line),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      dividerTheme: DividerThemeData(
        color: tokens.lineSubtle,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.elevated,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
        errorStyle: textTheme.labelSmall?.copyWith(color: tokens.danger),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          borderSide: BorderSide(color: tokens.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          borderSide: BorderSide(color: tokens.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          borderSide: BorderSide(color: tokens.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
          borderSide: BorderSide(color: tokens.danger, width: 1.5),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? tokens.accentSoft
                : tokens.elevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? tokens.accent
                : tokens.inkSecondary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.selected)
                  ? tokens.accent.withValues(alpha: 0.5)
                  : tokens.line,
            );
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
            ),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.onAccent;
          return isDark ? tokens.inkSecondary : tokens.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.accent;
          return tokens.surface;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return tokens.inkMuted;
        }),
        trackOutlineWidth: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected) ? 0.0 : 1.5;
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: tokens.elevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: tokens.ink),
        actionTextColor: tokens.accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
          side: BorderSide(color: tokens.line),
        ),
      ),
    );
  }

  static TextTheme _buildTextTheme(RidgeTokens tokens) {
    return TextTheme(
      headlineMedium: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: -0.3,
        color: tokens.ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: -0.25,
        color: tokens.ink,
      ),
      titleLarge: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: tokens.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: tokens.ink,
      ),
      titleSmall: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: tokens.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: tokens.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: tokens.inkSecondary,
      ),
      bodySmall: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: tokens.inkMuted,
      ),
      labelLarge: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: tokens.ink,
      ),
      labelMedium: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.2,
        color: tokens.inkSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: RidgeTokens.sansFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.4,
        color: tokens.inkMuted,
      ),
    );
  }
}
