import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/photos/model/photo_models.dart';
import 'package:ridge_mobile/features/photos/widgets/photo_pin_layer.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

void main() {
  testWidgets(
    'buildPhotoPinLayer renders full-bleed ClipOval cover thumbnails with 48dp tap targets',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('ridge_pin_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      // 1x1 transparent PNG bytes
      final file = File('${tempDir.path}/sample.png');
      file.writeAsBytesSync(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ]);

      final localPin = MapPhotoPin(
        id: 'local-1',
        coord: const GeoCoord(lon: 20.0, lat: 49.2),
        pendingUpload: PendingPhotoUploadItem(
          id: 'local-1',
          routeId: 'r-1',
          localFilePath: file.path,
          originalFilename: 'sample.png',
          lon: 20.0,
          lat: 49.2,
          tzOffsetMinutes: 60,
          createdAt: DateTime.utc(2026, 12, 10, 10),
          status: PendingPhotoStatus.queued,
          attempts: 0,
        ),
      );

      const serverPin = MapPhotoPin(
        id: 'server-1',
        coord: GeoCoord(lon: 20.01, lat: 49.21),
        routePhoto: RoutePhoto(
          id: 'server-1',
          routeId: 'r-1',
          uploaderDisplayName: 'Jan',
          originalFilename: 'IMG_1.jpg',
          status: PhotoProcessingStatus.ready,
          width: 1600,
          height: 1200,
          sizeBytes: 12000,
          lon: 20.01,
          lat: 49.21,
          locationSource: PhotoLocationSource.exif,
          createdAt: '2026-12-10T10:00:00Z',
        ),
      );

      MapPhotoPin? tapped;
      final layer =
          buildPhotoPinLayer(
                pins: [localPin, serverPin],
                imageHeaders: const {},
                onTapPin: (pin) => tapped = pin,
              )
              as WidgetLayer;

      expect(layer.markers.length, 2);
      expect(layer.markers[0].size, const Size(48, 48));

      await tester.pumpWidget(
        MaterialApp(
          theme: RidgeTheme.dark(),
          home: Scaffold(
            body: Row(
              children: [
                SizedBox(width: 48, height: 48, child: layer.markers[0].child),
                SizedBox(width: 48, height: 48, child: layer.markers[1].child),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsNWidgets(2));
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);

      final fileImage = tester.widget<Image>(find.byType(Image).first);
      expect(fileImage.fit, BoxFit.cover);
      expect(fileImage.alignment, Alignment.center);
      expect(fileImage.width, double.infinity);
      expect(fileImage.height, double.infinity);

      await tester.tap(find.byType(GestureDetector).first);
      expect(tapped?.id, 'local-1');
    },
  );
}
