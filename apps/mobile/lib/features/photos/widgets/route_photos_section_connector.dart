import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/geo/distance.dart';
import '../../map/state/map_controller.dart';
import '../../routes/model/route_detail_models.dart';
import '../model/photo_models.dart';
import '../screens/photo_lightbox_screen.dart';
import '../state/photo_upload_queue.dart';
import '../state/route_photos_controller.dart';
import 'gpx_match_dialog.dart';
import 'photo_pin_picker_sheet.dart';
import 'route_photo_strip.dart';

/// Wires `RoutePhotosController` + `PhotoUploadQueueController` into `RouteDetailScreen`
/// including Lightbox, manual map pin editing, and GPX timestamp matching.
class RoutePhotosSectionConnector extends ConsumerWidget {
  const RoutePhotosSectionConnector({
    super.key,
    required this.route,
    required this.styleJson,
  });

  final SavedRoute route;
  final String styleJson;

  Future<void> _addCamera(BuildContext context, WidgetRef ref) async {
    try {
      final fix = ref.read(mapControllerProvider).latestFix;
      final added = await ref
          .read(routePhotosControllerProvider(route.id).notifier)
          .captureFromCamera(lon: fix?.longitude, lat: fix?.latitude);
      if (added > 0 && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Dodano zdjęcie.')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie udało się zrobić zdjęcia.')),
        );
      }
    }
  }

  Future<void> _addGallery(BuildContext context, WidgetRef ref) async {
    try {
      final added = await ref
          .read(routePhotosControllerProvider(route.id).notifier)
          .pickFromGallery();
      if (added > 0 && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dodano: ${formatPhotoCountPolish(added)}.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie udało się wybrać zdjęć.')),
        );
      }
    }
  }

  Future<void> _openGpxMatch(BuildContext context, WidgetRef ref) async {
    final opts = await showModalBottomSheet<GpxMatchOptions>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const GpxMatchSheet(),
    );
    if (opts == null || !context.mounted) return;
    try {
      final res = await ref
          .read(routePhotosControllerProvider(route.id).notifier)
          .matchPhotosToGpx(
            timeOffsetSecs: opts.timeOffsetSecs,
            overwriteGpxMatches: opts.overwriteGpxMatches,
          );
      if (context.mounted) {
        final msg = res.matchedCount > 0
            ? 'Dopasowano: ${formatPhotoCountPolish(res.matchedCount)}.'
            : 'Brak nowych dopasowań GPX.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } on ApiError catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(err.userMessage)));
      }
    }
  }

  void _openLightbox(
    BuildContext context,
    WidgetRef ref, {
    required List<RoutePhoto> photos,
    required List<PendingPhotoUploadItem> pending,
    required Map<String, String> imageHeaders,
    required int initialIndex,
  }) {
    final entries = <LightboxPhotoEntry>[
      for (final p in photos) LightboxPhotoEntry.server(p),
      for (final q in pending) LightboxPhotoEntry.local(q),
    ];
    if (entries.isEmpty) return;

    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => PhotoLightboxScreen(
          entries: entries,
          initialIndex: initialIndex,
          imageHeaders: imageHeaders,
          canEdit: route.canEdit,
          onShowOnMap: (GeoCoord coord) {
            ref
                .read(mapControllerProvider.notifier)
                .flyToCoord(coord, zoom: 16);
            context.go(AppRoutes.map);
          },
          onEditPin: (RoutePhoto photo) async {
            final pick = await showModalBottomSheet<PhotoPinPickResult>(
              context: routeCtx,
              useRootNavigator: true,
              useSafeArea: true,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => PhotoPinPickerSheet(
                styleJson: styleJson,
                initialCoord: photo.coord,
                routeCoords: route.routeCoords,
              ),
            );
            if (pick == null) return null;
            try {
              return await ref
                  .read(routePhotosControllerProvider(route.id).notifier)
                  .updatePhotoLocation(
                    photo.id,
                    lon: pick.coord?.lon,
                    lat: pick.coord?.lat,
                    clearLocation: pick.clearLocation,
                  );
            } on ApiError catch (err) {
              if (routeCtx.mounted) {
                ScaffoldMessenger.of(
                  routeCtx,
                ).showSnackBar(SnackBar(content: Text(err.userMessage)));
              }
              return null;
            }
          },
          onDeletePhoto: (RoutePhoto photo) async {
            try {
              await ref
                  .read(routePhotosControllerProvider(route.id).notifier)
                  .deletePhoto(photo.id);
              return true;
            } on ApiError catch (err) {
              if (routeCtx.mounted) {
                ScaffoldMessenger.of(
                  routeCtx,
                ).showSnackBar(SnackBar(content: Text(err.userMessage)));
              }
              return false;
            }
          },
          onCancelPending: (PendingPhotoUploadItem item) async {
            await ref
                .read(photoUploadQueueProvider.notifier)
                .cancelUpload(item.id);
            return true;
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoState = ref.watch(routePhotosControllerProvider(route.id));
    final pending = ref.watch(
      photoUploadQueueProvider.select((s) => s.itemsForRoute(route.id)),
    );

    return RoutePhotoStrip(
      photos: photoState.photos,
      pendingUploads: pending,
      imageHeaders: photoState.imageHeaders,
      canEdit: route.canEdit,
      isLoading: photoState.isLoading,
      isMatchingGpx: photoState.isMatchingGpx,
      onAddCamera: () => _addCamera(context, ref),
      onAddGallery: () => _addGallery(context, ref),
      onTapPhoto: (idx) => _openLightbox(
        context,
        ref,
        photos: photoState.photos,
        pending: pending,
        imageHeaders: photoState.imageHeaders,
        initialIndex: idx,
      ),
      onTapPending: (item) {
        final idx = photoState.photos.length + pending.indexOf(item);
        _openLightbox(
          context,
          ref,
          photos: photoState.photos,
          pending: pending,
          imageHeaders: photoState.imageHeaders,
          initialIndex: idx,
        );
      },
      onOpenGpxMatch: () => _openGpxMatch(context, ref),
    );
  }
}
