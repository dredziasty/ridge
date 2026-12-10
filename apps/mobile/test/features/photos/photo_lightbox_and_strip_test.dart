import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/photos/model/photo_models.dart';
import 'package:ridge_mobile/features/photos/screens/photo_lightbox_screen.dart';
import 'package:ridge_mobile/features/photos/screens/route_photos_gallery_screen.dart';
import 'package:ridge_mobile/features/photos/state/photo_upload_queue.dart';
import 'package:ridge_mobile/features/photos/state/route_photos_controller.dart';
import 'package:ridge_mobile/features/photos/widgets/gpx_match_dialog.dart';
import 'package:ridge_mobile/features/photos/widgets/lightbox_photo_stage.dart';
import 'package:ridge_mobile/features/photos/widgets/route_photo_strip.dart';
import 'package:ridge_mobile/features/routes/model/route_detail_models.dart';
import 'package:ridge_mobile/features/routes/model/route_models.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

class _GalleryRoutePhotosController extends RoutePhotosController {
  _GalleryRoutePhotosController(super.routeId, this._photos);

  final List<RoutePhoto> _photos;

  @override
  RoutePhotosState build() =>
      RoutePhotosState(routeId: routeId, photos: _photos, isLoading: false);
}

class _GalleryPhotoQueue extends PhotoUploadQueueController {
  @override
  PhotoQueueState build() => const PhotoQueueState();
}

RoutePhoto _samplePhoto({
  required String id,
  double? lon = 20.088,
  double? lat = 49.179,
  PhotoProcessingStatus status = PhotoProcessingStatus.ready,
}) {
  return RoutePhoto(
    id: id,
    routeId: 'r-1',
    uploaderDisplayName: 'Jan Góral',
    originalFilename: 'IMG_$id.jpg',
    status: status,
    width: 1600,
    height: 1200,
    sizeBytes: 380000,
    takenAt: '2026-08-14T10:15:00Z',
    lon: lon,
    lat: lat,
    locationSource: lon != null
        ? PhotoLocationSource.exif
        : PhotoLocationSource.none,
    createdAt: '2026-08-14T12:00:00Z',
  );
}

void main() {
  testWidgets(
    'PhotoLightboxScreen navigates entries, opens info sheet, shows on map, and deletes with confirmation',
    (tester) async {
      GeoCoord? shownOnMap;
      String? deletedId;

      final entries = [
        LightboxPhotoEntry.server(_samplePhoto(id: '1')),
        LightboxPhotoEntry.server(_samplePhoto(id: '2', lon: null, lat: null)),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: RidgeTheme.dark(),
          home: PhotoLightboxScreen(
            entries: entries,
            initialIndex: 0,
            imageHeaders: const {},
            canEdit: true,
            onShowOnMap: (c) => shownOnMap = c,
            onEditPin: (p) async => p,
            onDeletePhoto: (p) async {
              deletedId = p.id;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Mapa'), findsOneWidget);
      expect(find.text('Zmień pin'), findsOneWidget);
      expect(find.text('Usuń'), findsOneWidget);

      // Open details sheet and verify metadata.
      await tester.tap(find.byTooltip('Szczegóły'));
      await tester.pumpAndSettle();
      expect(find.text('Szczegóły zdjęcia'), findsOneWidget);
      expect(find.text('Jan Góral'), findsOneWidget);
      expect(find.text('GPS z aparatu'), findsOneWidget);
      await tester.tap(find.byTooltip('Zamknij'));
      await tester.pumpAndSettle();

      // Confirm deletion removes photo 1 and leaves 1 / 1.
      await tester.tap(find.text('Usuń'));
      await tester.pumpAndSettle();
      expect(find.text('Usunąć zdjęcie?'), findsOneWidget);
      await tester.tap(find.widgetWithText(RidgeDangerButton, 'Usuń'));
      await tester.pumpAndSettle();
      expect(deletedId, '1');
      expect(find.text('1 / 1'), findsOneWidget);
      expect(shownOnMap, isNull);
    },
  );

  test(
    'buildDoubleTapZoomMatrix anchors focal point and clamps within viewport bounds',
    () {
      const viewport = Size(400, 900);
      final centered = buildDoubleTapZoomMatrix(
        viewportSize: viewport,
        focalPoint: const Offset(200, 450),
      );
      expect(centered.getMaxScaleOnAxis(), closeTo(2.5, 1e-6));
      final mappedCenter = MatrixUtils.transformPoint(
        centered,
        const Offset(200, 450),
      );
      expect(mappedCenter.dx, closeTo(200, 1e-4));
      expect(mappedCenter.dy, closeTo(450, 1e-4));

      // Edge taps clamp translation so scaled image stays inside viewport
      final topLeft = buildDoubleTapZoomMatrix(
        viewportSize: viewport,
        focalPoint: const Offset(-10, -20),
      );
      expect(topLeft.entry(0, 3), 0.0);
      expect(topLeft.entry(1, 3), 0.0);

      final bottomRight = buildDoubleTapZoomMatrix(
        viewportSize: viewport,
        focalPoint: const Offset(450, 950),
      );
      expect(bottomRight.entry(0, 3), closeTo(400 * (1 - 2.5), 1e-4));
      expect(bottomRight.entry(1, 3), closeTo(900 * (1 - 2.5), 1e-4));
    },
  );

  testWidgets(
    'ZoomablePhotoPage double-tap zooms around tap point, toggles back to 1x, and notifies zoom state',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final zoomStates = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: RidgeTheme.dark(),
          home: Scaffold(
            body: ZoomablePhotoPage(
              entry: LightboxPhotoEntry.server(_samplePhoto(id: '1')),
              imageHeaders: const {},
              onToggleChrome: () {},
              onZoomChanged: zoomStates.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      final controller = viewer.transformationController!;

      // Double-tap near viewport center -> scales 2.5x while keeping center pinned
      await tester.tapAt(const Offset(200, 450));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(200, 450));
      await tester.pumpAndSettle();

      expect(controller.value.getMaxScaleOnAxis(), closeTo(2.5, 0.01));
      final mapped = MatrixUtils.transformPoint(
        controller.value,
        const Offset(200, 450),
      );
      expect(mapped.dx, closeTo(200, 1.0));
      expect(mapped.dy, closeTo(450, 1.0));
      expect(zoomStates.last, isTrue);

      // Second double-tap resets smoothly to 1.0x identity
      await tester.tapAt(const Offset(200, 450));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(200, 450));
      await tester.pumpAndSettle();

      expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));
      expect(zoomStates.last, isFalse);
    },
  );

  testWidgets(
    'RoutePhotoStrip hides for read-only viewer when empty, stays compact for 37 photos, and shows GPX match only for unlocated photos',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: RidgeTheme.dark(),
          home: Scaffold(
            body: RoutePhotoStrip(
              photos: const [],
              pendingUploads: const [],
              imageHeaders: const {},
              canEdit: false,
              isLoading: false,
              isMatchingGpx: false,
              onAddCamera: () {},
              onAddGallery: () {},
              onTapPhoto: (_) {},
              onTapPending: (_) {},
              onOpenGpxMatch: () {},
            ),
          ),
        ),
      );
      expect(find.text('Zdjęcia'), findsNothing);

      final manyPhotos = [for (var i = 0; i < 37; i++) _samplePhoto(id: '$i')];
      var openAllCalls = 0;

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          MaterialApp(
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
                child: RoutePhotoStrip(
                  photos: manyPhotos,
                  pendingUploads: const [],
                  imageHeaders: const {},
                  canEdit: true,
                  isLoading: false,
                  isMatchingGpx: false,
                  onAddCamera: () {},
                  onAddGallery: () {},
                  onTapPhoto: (_) {},
                  onTapPending: (_) {},
                  onOpenGpxMatch: () {},
                  onOpenAll: () => openAllCalls++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Zdjęcia'), findsOneWidget);
        expect(find.text('37'), findsOneWidget);
        expect(find.text('Wszystkie'), findsOneWidget);
        expect(find.byTooltip('Dodaj zdjęcia'), findsOneWidget);
        // All 37 photos already have GPS coords -> inline GPX match button stays hidden.
        expect(find.text('Dopasuj zdjęcia po czasie GPX'), findsNothing);

        // Card height stays strictly bounded (< 240dp) even with 37 photos.
        final stripSize = tester.getSize(find.byType(RoutePhotoStrip));
        expect(stripSize.height, lessThan(240));
      }

      await tester.tap(find.text('Wszystkie'));
      await tester.pumpAndSettle();
      expect(openAllCalls, 1);

      // Unlocated timestamped photo triggers exception-only inline GPX match button.
      await tester.pumpWidget(
        MaterialApp(
          theme: RidgeTheme.dark(),
          home: Scaffold(
            body: RoutePhotoStrip(
              photos: [_samplePhoto(id: 'u1', lon: null, lat: null)],
              pendingUploads: const [],
              imageHeaders: const {},
              canEdit: true,
              isLoading: false,
              isMatchingGpx: false,
              onAddCamera: () {},
              onAddGallery: () {},
              onTapPhoto: (_) {},
              onTapPending: (_) {},
              onOpenGpxMatch: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dopasuj zdjęcia po czasie GPX'), findsOneWidget);
    },
  );

  testWidgets('GpxMatchSheet validates range and returns parsed options', (
    tester,
  ) async {
    GpxMatchOptions? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: RidgeTheme.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: RidgePrimaryButton(
              label: 'Open',
              onPressed: () async {
                result = await showModalBottomSheet<GpxMatchOptions>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const GpxMatchSheet(),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '15');
    await tester.tap(find.byType(SwitchListTile));
    await tester.tap(find.text('Dopasuj'));
    await tester.pumpAndSettle();

    expect(result?.timeOffsetSecs, 900);
    expect(result?.overwriteGpxMatches, isTrue);
  });

  testWidgets(
    'RoutePhotosGalleryScreen renders lazy grid with count and editor actions in dark & light at 1.3x',
    (tester) async {
      final manyPhotos = [for (var i = 0; i < 37; i++) _samplePhoto(id: '$i')];
      const route = SavedRoute(
        summary: RouteSummary(
          id: 'r-1',
          name: 'Grześ - Rakoń - Wołowiec',
          distanceKm: 18.2,
          createdAt: '2026-08-14T10:00:00Z',
          accessRole: RouteAccessRole.owner,
        ),
        routeCoords: [
          GeoCoord(lon: 19.77, lat: 49.23),
          GeoCoord(lon: 19.76, lat: 49.21),
        ],
      );

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(theme.brightness),
            overrides: [
              routePhotosControllerProvider('r-1').overrideWith(
                () => _GalleryRoutePhotosController('r-1', manyPhotos),
              ),
              photoUploadQueueProvider.overrideWith(_GalleryPhotoQueue.new),
            ],
            child: MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const RoutePhotosGalleryScreen(
                route: route,
                styleJson: '{}',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Zdjęcia'), findsOneWidget);
        expect(find.text('37'), findsOneWidget);
        expect(find.byTooltip('Dopasuj zdjęcia po czasie GPX'), findsOneWidget);
        expect(find.byTooltip('Dodaj zdjęcia'), findsOneWidget);
      }
    },
  );
}
