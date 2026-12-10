import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/app/app.dart';
import 'package:ridge_mobile/app/splash_screen.dart';
import 'package:ridge_mobile/app/theme_mode_provider.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/screens/login_screen.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/map/state/offline_pack_manager.dart';
import 'package:ridge_mobile/features/profile/screens/profile_screen.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedAuthController extends AuthController {
  _FixedAuthController(this._initial);

  final AuthState _initial;
  int logoutCalls = 0;
  String? lastSignInUrl;

  @override
  AuthState build() => _initial;

  @override
  Future<void> signInWithSso(String rawUrl) async {
    lastSignInUrl = rawUrl;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    state = AuthState(
      status: AuthStatus.unauthenticated,
      serverConfig: state.serverConfig,
    );
  }
}

class _StaticOfflinePackManager extends OfflinePackManager {
  @override
  OfflinePacksState build() => const OfflinePacksState(isLoading: false);
}

const _demoServer = ServerConfig(
  displayUrl: 'https://ridge.tatry.example',
  apiBaseUrl: 'https://ridge.tatry.example/api',
);

const _demoUser = UserProfile(
  id: 'u-42',
  username: 'marek',
  displayName: 'Marek Kowalski',
  role: UserRole.admin,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'LoginScreen renders without overflow in ${mode.name} mode at textScaler 1.3',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(
                () => _FixedAuthController(
                  const AuthState(
                    status: AuthStatus.unauthenticated,
                    serverConfig: _demoServer,
                    errorMessage:
                        'Logowanie jest chwilowo niedostępne. Spróbuj za chwilę.',
                  ),
                ),
              ),
            ],
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: MaterialApp(
                theme: RidgeTheme.light(),
                darkTheme: RidgeTheme.dark(),
                themeMode: mode,
                home: const LoginScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ridge'), findsOneWidget);
        expect(
          find.text('Planer tras górskich i studio modeli 3D.'),
          findsOneWidget,
        );
        expect(find.text('Adres serwera'), findsOneWidget);
        expect(find.text('Zaloguj się przez SSO'), findsOneWidget);
        expect(find.text('Sprawdź serwer'), findsNothing);
        expect(find.textContaining('/health'), findsNothing);
        expect(find.textContaining('PKCE'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProfileScreen shows user, server URL, offline badge, and logout confirmation in ${mode.name} at 1.3x',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fakeController = _FixedAuthController(
          const AuthState(
            status: AuthStatus.authenticated,
            user: _demoUser,
            serverConfig: _demoServer,
            connectionMode: ConnectionMode.offlineCached,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(() => fakeController),
              offlinePackManagerProvider.overrideWith(
                _StaticOfflinePackManager.new,
              ),
            ],
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: MaterialApp(
                theme: RidgeTheme.light(),
                darkTheme: RidgeTheme.dark(),
                themeMode: mode,
                home: const ProfileScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Marek Kowalski'), findsOneWidget);
        expect(find.text('@marek'), findsOneWidget);
        expect(find.text('Administrator'), findsOneWidget);
        expect(find.text('Offline'), findsOneWidget);
        expect(find.text('Online'), findsNothing);
        expect(find.byIcon(Icons.offline_pin_outlined), findsNothing);
        expect(find.text('https://ridge.tatry.example'), findsOneWidget);
        expect(find.textContaining('API:'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Wyloguj'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Wyloguj'));
        await tester.pumpAndSettle();

        expect(find.text('Wylogować się?'), findsOneWidget);
        await tester.tap(find.text('Wyloguj').last);
        await tester.pumpAndSettle();

        expect(fakeController.logoutCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('SplashScreen renders cleanly at 1.3x text scaling', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(1.3),
          disableAnimations: true,
        ),
        child: MaterialApp(home: SplashScreen()),
      ),
    );
    expect(find.text('Ridge'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('App routes unauthenticated users from Splash to LoginScreen', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FixedAuthController(
              const AuthState(status: AuthStatus.unauthenticated),
            ),
          ),
        ],
        child: const RidgeApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
    'ProfileScreen hides Online pill and offline tick icon when online',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              () => _FixedAuthController(
                const AuthState(
                  status: AuthStatus.authenticated,
                  user: _demoUser,
                  serverConfig: _demoServer,
                  connectionMode: ConnectionMode.online,
                ),
              ),
            ),
            offlinePackManagerProvider.overrideWith(
              _StaticOfflinePackManager.new,
            ),
          ],
          child: MaterialApp(
            theme: RidgeTheme.dark(),
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Administrator'), findsOneWidget);
      expect(find.text('Online'), findsNothing);
      expect(find.text('Offline'), findsNothing);
      expect(find.text('Mapy offline'), findsOneWidget);
      expect(find.byIcon(Icons.offline_pin_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ProfileScreen theme selection updates themeModeProvider', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    late WidgetRef capturedRef;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offlinePackManagerProvider.overrideWith(
            _StaticOfflinePackManager.new,
          ),
          authControllerProvider.overrideWith(
            () => _FixedAuthController(
              const AuthState(
                status: AuthStatus.authenticated,
                user: _demoUser,
                serverConfig: _demoServer,
                connectionMode: ConnectionMode.online,
              ),
            ),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            capturedRef = ref;
            return const RidgeApp();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Jasny'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Jasny'));
    await tester.pumpAndSettle();

    expect(capturedRef.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets(
    'LoginScreen hides server URL input and signs in using locked server URL when configured',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final fakeAuth = _FixedAuthController(
        const AuthState(status: AuthStatus.unauthenticated),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lockedServerUrlProvider.overrideWithValue(
              'https://ridge.tatry.example',
            ),
            authControllerProvider.overrideWith(() => fakeAuth),
          ],
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: MaterialApp(
              theme: RidgeTheme.dark(),
              home: const LoginScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Adres serwera'), findsNothing);
      expect(find.byType(RidgeTextField), findsNothing);
      expect(find.text('Zaloguj się przez SSO'), findsOneWidget);

      await tester.tap(find.text('Zaloguj się przez SSO'));
      await tester.pump();

      expect(fakeAuth.lastSignInUrl, 'https://ridge.tatry.example');
      expect(tester.takeException(), isNull);
    },
  );
}
