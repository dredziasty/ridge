import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Color _alphaComposite(Color fg, Color bg) => Color.alphaBlend(fg, bg);

void main() {
  test(
    'RidgeTheme tokens satisfy WCAG AA >= 4.5:1 contrast in dark and light',
    () {
      for (final tokens in [RidgeTokens.dark, RidgeTokens.light]) {
        expect(
          _contrastRatio(tokens.onAccent, tokens.accent),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(tokens.accent, tokens.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            tokens.accent,
            _alphaComposite(tokens.accentSoft, tokens.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            tokens.accent,
            _alphaComposite(tokens.accentSoft, tokens.canvas),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(Colors.white, tokens.dangerSolid),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(tokens.ink, tokens.canvas),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(tokens.ink, tokens.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(tokens.inkSecondary, tokens.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(tokens.inkMuted, tokens.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            tokens.danger,
            _alphaComposite(tokens.dangerSoft, tokens.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            tokens.warning,
            _alphaComposite(tokens.warningSoft, tokens.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            tokens.success,
            _alphaComposite(tokens.successSoft, tokens.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            tokens.info,
            _alphaComposite(tokens.infoSoft, tokens.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
      }

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        expect(
          _contrastRatio(theme.colorScheme.onError, theme.colorScheme.error),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            theme.colorScheme.onTertiary,
            theme.colorScheme.tertiary,
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    },
  );

  test('RidgeTheme configures Alpine Slate dark and Daylight light tokens', () {
    final dark = RidgeTheme.dark();
    final light = RidgeTheme.light();

    expect(dark.brightness, Brightness.dark);
    expect(dark.scaffoldBackgroundColor, RidgePalette.darkCanvas);
    expect(dark.colorScheme.primary, RidgePalette.darkAccent);

    expect(light.brightness, Brightness.light);
    expect(light.scaffoldBackgroundColor, RidgePalette.lightCanvas);
    expect(light.colorScheme.primary, RidgePalette.lightAccent);

    for (final theme in [dark, light]) {
      expect(theme.navigationBarTheme.indicatorColor, Colors.transparent);
      expect(theme.navigationRailTheme.useIndicator, isFalse);
      expect(theme.navigationRailTheme.indicatorColor, Colors.transparent);
    }

    final telemetry = RidgeTokens.dark.telemetryStyle();
    expect(telemetry.fontFamily, 'JetBrainsMono');
    expect(
      telemetry.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  testWidgets('renders buttons with >=48dp / 56dp field targets and states', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: RidgeTheme.light(),
        darkTheme: RidgeTheme.dark(),
        themeMode: ThemeMode.dark,
        home: MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(1.3),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const RidgeLogo(
                    variant: RidgeLogoVariant.tile,
                    size: 48,
                    decorative: false,
                  ),
                  const RidgeLogo(variant: RidgeLogoVariant.mark, size: 24),
                  const SizedBox(height: 12),
                  RidgePrimaryButton(
                    label: 'Zaloguj się przez SSO',
                    icon: Icons.key_rounded,
                    onPressed: () => tapped = true,
                  ),
                  const SizedBox(height: 12),
                  RidgeSecondaryButton(
                    label: 'Sprawdź połączenie',
                    onPressed: () {},
                  ),
                  const SizedBox(height: 12),
                  const RidgeInlineBanner(
                    message: 'Brak połączenia z serwerem.',
                    tone: RidgeTone.warning,
                  ),
                  const SizedBox(height: 12),
                  const RidgeStatusPill(
                    label: 'Tryb offline',
                    tone: RidgeTone.info,
                  ),
                  const SizedBox(height: 12),
                  const RidgeSkeletonBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final primarySize = tester.getSize(find.byType(RidgePrimaryButton));
    expect(primarySize.height, greaterThanOrEqualTo(56));

    final secondarySize = tester.getSize(find.byType(RidgeSecondaryButton));
    expect(secondarySize.height, greaterThanOrEqualTo(48));

    await tester.tap(find.byType(RidgePrimaryButton));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
