import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

void main() {
  group('RouteColors helpers', () {
    test(
      'sanitizeHex normalizes valid 6-digit hex and falls back otherwise',
      () {
        expect(
          RouteColors.sanitizeHex(
            ' #EC4899 ',
            fallback: RouteColors.defaultDisplayHex,
          ),
          '#ec4899',
        );
        expect(
          RouteColors.sanitizeHex(
            '#fff',
            fallback: RouteColors.defaultPlanningHex,
          ),
          '#ec4899',
        );
        expect(
          RouteColors.sanitizeHex(
            null,
            fallback: RouteColors.defaultDisplayHex,
          ),
          '#f97316',
        );
      },
    );

    test(
      'parseColor and labelForHex handle curated presets and custom hexes',
      () {
        expect(
          RouteColors.parseColor(
            '#0ea5e9',
            fallback: RouteColors.defaultDisplayHex,
          ),
          const Color(0xFF0EA5E9),
        );
        expect(RouteColors.labelForHex('#ec4899'), 'Magenta');
        expect(RouteColors.labelForHex('#f97316'), 'Pomarańcz szlakowy');
        expect(RouteColors.labelForHex('#1234ab'), '#1234AB');
      },
    );

    test(
      'adaptForChartSurface keeps dark exact and deepens bright light hues',
      () {
        const amber = Color(0xFFF59E0B);
        expect(RouteColors.adaptForChartSurface(amber, isDark: true), amber);

        final adaptedLight = RouteColors.adaptForChartSurface(
          amber,
          isDark: false,
        );
        expect(
          adaptedLight.computeLuminance(),
          lessThan(amber.computeLuminance()),
        );
        expect(
          HSLColor.fromColor(adaptedLight).lightness,
          lessThanOrEqualTo(0.41),
        );
      },
    );
  });

  group('RouteColorSwatches & RouteColorPickerSection', () {
    testWidgets(
      'RouteColorSwatches enforces >= 48x48dp touch targets and renders synced custom hex',
      (tester) async {
        String? picked;
        await tester.pumpWidget(
          MaterialApp(
            theme: RidgeTheme.dark(),
            home: Scaffold(
              body: RouteColorSwatches(
                selectedHex: '#123456',
                onChanged: (hex) => picked = hex,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Pomarańcz szlakowy'), findsOneWidget);
        expect(find.byTooltip('Magenta'), findsOneWidget);
        expect(find.byTooltip('Własny (#123456)'), findsOneWidget);

        final swatchSize = tester.getSize(find.byTooltip('Magenta'));
        expect(swatchSize.width, greaterThanOrEqualTo(48));
        expect(swatchSize.height, greaterThanOrEqualTo(48));

        await tester.tap(find.byTooltip('Błękit lodowcowy'));
        await tester.pump();
        expect(picked, '#0ea5e9');
      },
    );

    testWidgets(
      'RouteColorPickerSection renders cleanly in dark & light at 1.3x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
          String? pickedPlanning;
          String? pickedDisplay;
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(theme.brightness),
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: RouteColorPickerSection(
                    planningHex: RouteColors.defaultPlanningHex,
                    displayHex: RouteColors.defaultDisplayHex,
                    onPlanningChanged: (h) => pickedPlanning = h,
                    onDisplayChanged: (h) => pickedDisplay = h,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Planowanie'), findsOneWidget);
          expect(find.text('Wyświetlanie'), findsOneWidget);
          expect(find.text('Magenta'), findsOneWidget);
          expect(find.text('Pomarańcz szlakowy'), findsOneWidget);

          await tester.tap(find.byTooltip('Morski turkus').first);
          await tester.tap(find.byTooltip('Fiolet graniowy').last);
          await tester.pump();

          expect(pickedPlanning, '#14b8a6');
          expect(pickedDisplay, '#a855f7');
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
