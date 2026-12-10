import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/platform/location_adapter.dart';
import '../../../shared/platform/photo_picker_adapter.dart';
import '../../map/state/map_controller.dart';
import '../../navigation/state/active_nav_controller.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../model/photo_models.dart';
import '../screens/photo_lightbox_screen.dart';
import '../state/photo_upload_queue.dart';
import '../state/route_photos_controller.dart';

/// Captures a field photo during active GPS recording or follow-route navigation,
/// attaches the latest GPS fix immediately, persists it offline, and drops a local pin.
Future<void> captureFieldPhotoFromMap(
  BuildContext context,
  WidgetRef ref,
) async {
  try {
    final file = await ref.read(photoPickerAdapterProvider).captureFromCamera();
    if (file == null || !context.mounted) return;

    final mapFix = ref.read(mapControllerProvider).latestFix;
    final freshFix =
        mapFix ?? await ref.read(locationAdapterProvider).getCurrentFix();
    if (!context.mounted) return;

    final rec = ref.read(gpsRecorderControllerProvider);
    final nav = ref.read(activeNavControllerProvider);

    final String? localRecordingId = rec.isActive ? rec.sessionId : null;
    final String? routeId = localRecordingId == null
        ? (nav.isActive ? nav.route?.id : null)
        : null;

    await ref
        .read(photoUploadQueueProvider.notifier)
        .enqueuePhoto(
          file: file,
          routeId: routeId,
          localRecordingId: localRecordingId,
          lon: freshFix?.longitude,
          lat: freshFix?.latitude,
        );

    if (context.mounted) {
      final msg = localRecordingId != null
          ? 'Dodano zdjęcie do nagrania.'
          : 'Dodano zdjęcie do kolejki.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nie udało się zrobić zdjęcia.')),
      );
    }
  }
}

/// Collects visible map photo pins for the active recording session and/or displayed route.
({List<MapPhotoPin> pins, Map<String, String> headers}) collectMapPhotoPins(
  WidgetRef ref,
) {
  final rec = ref.watch(gpsRecorderControllerProvider);
  final mapState = ref.watch(mapControllerProvider);
  final activeNav = ref.watch(activeNavControllerProvider);
  final queue = ref.watch(photoUploadQueueProvider);

  final pins = <MapPhotoPin>[];
  var headers = const <String, String>{};

  if (rec.isActive && rec.sessionId != null) {
    pins.addAll(queue.pinsForRecording(rec.sessionId!));
  }

  final activeRouteId = activeNav.isActive
      ? activeNav.route?.id
      : mapState.activeRouteOverlay?.routeId;

  if (activeRouteId != null &&
      activeRouteId.isNotEmpty &&
      activeRouteId != '__gpx_preview__') {
    final routePhotos = ref.watch(routePhotosControllerProvider(activeRouteId));
    headers = routePhotos.imageHeaders;
    for (final photo in routePhotos.geotaggedPhotos) {
      pins.add(
        MapPhotoPin(id: photo.id, coord: photo.coord!, routePhoto: photo),
      );
    }
    pins.addAll(queue.pinsForRoute(activeRouteId));
  }

  return (pins: pins, headers: headers);
}

/// Opens [PhotoLightboxScreen] when the user taps a photo pin on `MapScreen`.
void openMapPhotoPinLightbox(
  BuildContext context,
  WidgetRef ref, {
  required MapPhotoPin tapped,
  required List<MapPhotoPin> allPins,
  required Map<String, String> imageHeaders,
}) {
  final entries = <LightboxPhotoEntry>[
    for (final p in allPins)
      if (p.routePhoto != null)
        LightboxPhotoEntry.server(p.routePhoto!)
      else if (p.pendingUpload != null)
        LightboxPhotoEntry.local(p.pendingUpload!),
  ];
  final idx = entries.indexWhere((e) => e.id == tapped.id);
  if (idx < 0) return;

  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => PhotoLightboxScreen(
        entries: entries,
        initialIndex: idx,
        imageHeaders: imageHeaders,
        canEdit: false,
        onShowOnMap: (coord) {
          ref.read(mapControllerProvider.notifier).flyToCoord(coord, zoom: 16);
        },
        onCancelPending: (item) async {
          await ref
              .read(photoUploadQueueProvider.notifier)
              .cancelUpload(item.id);
          return true;
        },
      ),
    ),
  );
}
