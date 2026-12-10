import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/photos/model/photo_models.dart';
import 'package:ridge_mobile/features/profile/screens/sync_queue_screen.dart';
import 'package:ridge_mobile/features/profile/state/sync_queue_controller.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _SpySyncQueueController extends SyncQueueController {
  _SpySyncQueueController(this._initial);

  final SyncQueueState _initial;
  bool? toggledWifiOnly;
  int syncAllCalls = 0;
  final List<String> retriedRoutes = [];
  final List<String> cancelledRoutes = [];
  final List<String> retriedPhotos = [];
  final List<String> cancelledPhotos = [];

  @override
  SyncQueueState build() => _initial;

  @override
  Future<void> setWifiOnlyPhotos(bool value) async {
    toggledWifiOnly = value;
  }

  @override
  Future<void> syncAllNow() async {
    syncAllCalls++;
  }

  @override
  Future<void> retryRoute(String id) async {
    retriedRoutes.add(id);
  }

  @override
  Future<void> cancelRoute(String id) async {
    cancelledRoutes.add(id);
  }

  @override
  Future<void> retryPhoto(String id) async {
    retriedPhotos.add(id);
  }

  @override
  Future<void> cancelPhoto(String id) async {
    cancelledPhotos.add(id);
  }
}

void main() {
  testWidgets(
    'SyncQueueScreen renders empty queue and toggles Wi-Fi-only switch',
    (tester) async {
      final spy = _SpySyncQueueController(const SyncQueueState());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [syncQueueControllerProvider.overrideWith(() => spy)],
          child: MaterialApp(
            theme: RidgeTheme.dark(),
            home: const SyncQueueScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kolejka synchronizacji'), findsOneWidget);
      expect(find.text('Wysyłaj zdjęcia tylko przez Wi-Fi'), findsOneWidget);
      expect(find.text('Kolejka jest pusta'), findsOneWidget);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(spy.toggledWifiOnly, isTrue);
    },
  );

  testWidgets(
    'SyncQueueScreen renders pending routes, pending photos, Wi-Fi notice, and actions in dark & light at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        final spy = _SpySyncQueueController(
          SyncQueueState(
            wifiOnlyPhotos: true,
            isWaitingForWifi: true,
            pendingRoutes: [
              PendingRouteItem(
                id: 'rt-1',
                name: 'Wycieczka 14.08.2026',
                distanceKm: 12.35,
                status: 'pending',
                attempts: 1,
                createdAt: DateTime.utc(2026, 8, 14, 15, 0),
              ),
            ],
            pendingPhotos: [
              PendingPhotoUploadItem(
                id: 'ph-1',
                localFilePath: '/nonexistent/rysy.jpg',
                originalFilename: 'rysy_szczyt.jpg',
                routeId: 'r-1',
                tzOffsetMinutes: 120,
                takenAt: '2026-08-14T11:30:00Z',
                status: PendingPhotoStatus.queued,
                attempts: 0,
                createdAt: DateTime.utc(2026, 8, 14, 11, 30),
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(theme.brightness),
            overrides: [syncQueueControllerProvider.overrideWith(() => spy)],
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const SyncQueueScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Zdjęcia czekają na połączenie Wi-Fi.'),
          findsOneWidget,
        );
        expect(find.text('Wycieczka 14.08.2026'), findsOneWidget);
        expect(find.text('12.35 km'), findsOneWidget);
        expect(find.text('rysy_szczyt.jpg'), findsOneWidget);

        await tester.tap(find.text('Wyślij teraz'));
        await tester.pumpAndSettle();
        expect(spy.syncAllCalls, 1);

        final retryButtons = find.byTooltip('Ponów wysłanie');
        expect(retryButtons, findsNWidgets(2));
        await tester.tap(retryButtons.first);
        await tester.tap(retryButtons.last);
        await tester.pumpAndSettle();
        expect(spy.retriedRoutes, const ['rt-1']);
        expect(spy.retriedPhotos, const ['ph-1']);
      }
    },
  );
}
