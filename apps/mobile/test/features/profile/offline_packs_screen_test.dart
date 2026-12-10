import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/map/state/offline_pack_manager.dart';
import 'package:ridge_mobile/features/profile/screens/offline_packs_screen.dart';
import 'package:ridge_mobile/shared/geo/corridor_builder.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _SpyOfflinePackManager extends OfflinePackManager {
  _SpyOfflinePackManager(this._initial);

  final OfflinePacksState _initial;
  final List<String> deletedIds = [];
  final List<String> retriedIds = [];
  final List<String> cancelledRouteIds = [];
  int clearCacheCalls = 0;

  @override
  OfflinePacksState build() => _initial;

  @override
  Future<void> deletePack(OfflinePackRecord pack) async {
    deletedIds.add(pack.id);
  }

  @override
  Future<void> retryOrRefreshPack(OfflinePackRecord pack) async {
    retriedIds.add(pack.id);
  }

  @override
  Future<void> cancelDownload(String routeId) async {
    cancelledRouteIds.add(routeId);
  }

  @override
  Future<void> clearAmbientCache() async {
    clearCacheCalls++;
  }
}

OfflinePackRecord _samplePack({
  required String id,
  required String routeId,
  required String name,
  required OfflinePackStatus status,
  required int sizeBytes,
  String? errorMessage,
}) {
  return OfflinePackRecord(
    id: id,
    routeId: routeId,
    name: name,
    basemapId: 'freemap',
    basemapName: 'Freemap Outdoor',
    status: status,
    sizeBytes: sizeBytes,
    minZoom: 10,
    maxZoom: 15,
    tileCount: 340,
    regionIds: const [1, 2],
    boxes: const [
      CorridorBox(west: 20.0, south: 49.1, east: 20.1, north: 49.2),
    ],
    downloadedAt: status == OfflinePackStatus.ready
        ? DateTime.utc(2026, 8, 14, 10, 0)
        : null,
    errorMessage: errorMessage,
    updatedAt: DateTime.utc(2026, 8, 14, 10, 0),
  );
}

void main() {
  testWidgets('OfflinePacksScreen renders empty state and clears cache', (
    tester,
  ) async {
    final spy = _SpyOfflinePackManager(
      const OfflinePacksState(isLoading: false),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [offlinePackManagerProvider.overrideWith(() => spy)],
        child: MaterialApp(
          theme: RidgeTheme.dark(),
          home: const OfflinePacksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mapy offline'), findsOneWidget);
    expect(find.text('Brak pobranych pakietów'), findsOneWidget);
    expect(find.text('0\u00A0B'), findsOneWidget);

    await tester.tap(find.text('Wyczyść pamięć podręczną mapy'));
    await tester.pumpAndSettle();
    expect(spy.clearCacheCalls, 1);
  });

  testWidgets(
    'OfflinePacksScreen renders ready, downloading, and partial packs in dark & light at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final readyPack = _samplePack(
        id: 'route_r-1',
        routeId: 'r-1',
        name: 'Orla Perć z Zawratu',
        status: OfflinePackStatus.ready,
        sizeBytes: 6400 * 1024,
      );
      final activePack = _samplePack(
        id: 'route_r-2',
        routeId: 'r-2',
        name: 'Tarnica z Wołosatego',
        status: OfflinePackStatus.downloading,
        sizeBytes: 1200 * 1024,
      );
      final partialPack = _samplePack(
        id: 'route_r-3',
        routeId: 'r-3',
        name: 'Babia Góra Percią Akademików',
        status: OfflinePackStatus.partial,
        sizeBytes: 2100 * 1024,
        errorMessage:
            'Przerwano pobieranie kafelków z powodu błędu połączenia.',
      );

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        final spy = _SpyOfflinePackManager(
          OfflinePacksState(
            isLoading: false,
            packs: [readyPack, activePack, partialPack],
            activeDownloads: const {
              'r-2': OfflineDownloadProgressState(
                packId: 'route_r-2',
                routeId: 'r-2',
                completedBoxes: 2,
                totalBoxes: 5,
                completedTiles: 120,
                estimatedTotalTiles: 300,
                downloadedBytes: 1500 * 1024,
                progress: 0.45,
              ),
            },
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(theme.brightness),
            overrides: [offlinePackManagerProvider.overrideWith(() => spy)],
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const OfflinePacksScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 gotowy'), findsNothing);
        expect(find.text('Orla Perć z Zawratu'), findsOneWidget);
        expect(find.text('Gotowy'), findsNothing);
        expect(find.byIcon(Icons.offline_pin_outlined), findsNothing);
        expect(find.text('45%'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        // Cancel active download
        await tester.ensureVisible(find.text('Anuluj'));
        await tester.tap(find.text('Anuluj'));
        await tester.pumpAndSettle();
        expect(spy.cancelledRouteIds, ['r-2']);

        // Scroll to partial pack and tap Ponów
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -400),
        );
        await tester.pumpAndSettle();
        expect(find.text('Częściowy'), findsOneWidget);
        await tester.tap(find.text('Ponów'));
        await tester.pumpAndSettle();
        expect(spy.retriedIds, ['route_r-3']);

        // Delete ready pack through confirmation dialog
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, 400),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Usuń').first);
        await tester.pumpAndSettle();
        expect(find.text('Usunąć pakiet offline?'), findsOneWidget);
        await tester.tap(find.text('Usuń').last);
        await tester.pumpAndSettle();
        expect(spy.deletedIds, ['route_r-1']);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
