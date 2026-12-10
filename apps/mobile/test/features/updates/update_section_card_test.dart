import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/updates/model/update_models.dart';
import 'package:ridge_mobile/features/updates/state/update_controller.dart';
import 'package:ridge_mobile/features/updates/widgets/update_section_card.dart';
import 'package:ridge_mobile/shared/platform/app_updater_platform.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _StaticUpdateController extends UpdateController {
  _StaticUpdateController(this._fixedState);

  final UpdateState _fixedState;

  @override
  UpdateState build() => _fixedState;
}

Widget _wrap({
  required UpdateState state,
  required ThemeData theme,
  double textScale = 1.0,
}) {
  return ProviderScope(
    overrides: [
      updateControllerProvider.overrideWith(
        () => _StaticUpdateController(state),
      ),
    ],
    child: MaterialApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: UpdateSectionCard(),
          ),
        ),
      ),
    ),
  );
}

UpdateState _availableState() {
  const artifact = MobileReleaseArtifact(
    id: 'art-1',
    abi: 'arm64-v8a',
    fileName: 'ridge-v1.2.0-arm64-v8a.apk',
    sizeBytes: 36 * 1024 * 1024,
    sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    downloadUrl: '/mobile/releases/rel-2/artifacts/art-1/download',
  );
  return UpdateState(
    installedInfo: const InstalledAppInfo(
      versionName: '1.0.0',
      versionCode: 1,
      supportedAbis: ['arm64-v8a'],
    ),
    status: UpdateStatus.available,
    latestRelease: MobileRelease(
      id: 'rel-2',
      platform: 'android',
      versionName: '1.2.0',
      versionCode: 3,
      changelog: '- Lepsze mapy offline\n- Szybsze ładowanie szlaków',
      publishedAt: DateTime.utc(2026, 12, 9),
      artifacts: const [artifact],
      recommendedArtifact: artifact,
    ),
    selectedArtifact: artifact,
  );
}

void main() {
  testWidgets(
    'renders available update cleanly in Alpine Slate dark and Daylight light with 1.3x text scale',
    (tester) async {
      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          _wrap(state: _availableState(), theme: theme, textScale: 1.3),
        );
        await tester.pump();

        expect(find.text('Aktualizacja aplikacji'), findsOneWidget);
        expect(find.text('Nowa wersja v1.2.0'), findsOneWidget);
        expect(find.text('Pobierz i zainstaluj'), findsOneWidget);
        expect(find.byType(RidgeStatusPill), findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('renders permission required recovery actions', (tester) async {
    final state = _availableState().copyWith(
      status: UpdateStatus.permissionRequired,
      downloadedFilePath: '/cache/updates/ridge-3-arm64-v8a.apk',
      message: 'Android wymaga jednorazowego zezwolenia.',
    );

    await tester.pumpWidget(
      _wrap(state: state, theme: RidgeTheme.dark(), textScale: 1.3),
    );
    await tester.pump();

    expect(find.text('Otwórz ustawienia Androida'), findsOneWidget);
    expect(find.text('Zainstaluj pobrany plik'), findsOneWidget);
    expect(find.byType(RidgeStatusPill), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows up-to-date alert banner without any status pill badge', (
    tester,
  ) async {
    const upToDate = UpdateState(
      installedInfo: InstalledAppInfo(
        versionName: '1.2.1',
        versionCode: 4,
        supportedAbis: ['arm64-v8a'],
      ),
      status: UpdateStatus.upToDate,
      message: 'Masz najnowszą wersję aplikacji.',
    );

    await tester.pumpWidget(
      _wrap(state: upToDate, theme: RidgeTheme.dark(), textScale: 1.3),
    );
    await tester.pump();

    expect(find.text('Masz najnowszą wersję aplikacji.'), findsOneWidget);
    expect(find.byType(RidgeInlineBanner), findsOneWidget);
    expect(find.byType(RidgeStatusPill), findsNothing);
    expect(find.text('Aktualna'), findsNothing);
    expect(find.text('Android APK'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
