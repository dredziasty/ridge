import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/app/app.dart';
import 'package:ridge_mobile/app/splash_screen.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/routes/screens/routes_list_screen.dart';
import 'package:ridge_mobile/features/stats/screens/stats_screen.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthController extends AuthController {
  _TestAuthController(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;

  void emit(AuthState next) => state = next;
}

const _authenticatedState = AuthState(
  status: AuthStatus.authenticated,
  user: UserProfile(
    id: 'u-1',
    username: 'hiker',
    displayName: 'Jan Góral',
    role: UserRole.user,
  ),
  serverConfig: ServerConfig(
    displayUrl: 'https://ridge.example.com',
    apiBaseUrl: 'https://ridge.example.com/api',
  ),
  connectionMode: ConnectionMode.online,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'shows SplashScreen while initializing and transitions to 4-tab shell once authenticated',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      });

      final controller = _TestAuthController(
        const AuthState(status: AuthStatus.initializing),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authControllerProvider.overrideWith(() => controller),
          ],
          child: const RidgeApp(),
        ),
      );
      await tester.pump();

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Ridge'), findsOneWidget);

      controller.emit(_authenticatedState);
      await tester.pumpAndSettle();

      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Mapa'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'navigates across all 4 Polish tabs and switches theme in Profil',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authControllerProvider.overrideWith(
              () => _TestAuthController(_authenticatedState),
            ),
          ],
          child: const RidgeApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.text('Trasy'));
      await tester.pumpAndSettle();
      expect(find.byType(RoutesListScreen), findsOneWidget);

      await tester.tap(find.text('Statystyki'));
      await tester.pumpAndSettle();
      expect(find.byType(StatsScreen), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Jan Góral'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Jasny'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Jasny'));
      await tester.pumpAndSettle();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.light);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ridge_theme_mode'), 'light');
    },
  );

  testWidgets(
    'uses NavigationRail on tablet width and scales cleanly at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authControllerProvider.overrideWith(
              () => _TestAuthController(_authenticatedState),
            ),
          ],
          child: const MediaQuery(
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
