import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/app/app.dart';
import 'package:ridge_mobile/app/splash_screen.dart';
import 'package:ridge_mobile/app/theme_mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'shows SplashScreen while bootstrap is pending and routes to shell',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final completer = Completer<bool>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appBootstrapProvider.overrideWith((ref) => completer.future),
          ],
          child: const RidgeApp(),
        ),
      );
      await tester.pump();

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Ridge'), findsOneWidget);

      completer.complete(true);
      await tester.pumpAndSettle();

      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Mapa'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets('navigates across all 4 Polish tabs and switches theme in Profil', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: RidgeApp()));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await tester.tap(find.text('Trasy'));
    await tester.pumpAndSettle();
    expect(find.text('Trasy w przygotowaniu'), findsOneWidget);

    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    expect(find.text('Statystyki w przygotowaniu'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Motyw'), findsOneWidget);

    // Switch from default Alpine Slate (dark) to Daylight High-Contrast (light)
    await tester.tap(find.text('Jasny'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.light);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ridge_theme_mode'), 'light');
  });

  testWidgets(
    'uses NavigationRail on tablet width and scales cleanly at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: RidgeApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Motyw'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
