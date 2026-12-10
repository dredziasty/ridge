import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../routes/model/route_detail_models.dart';
import '../screens/route_photos_gallery_screen.dart';
import '../state/photo_upload_queue.dart';
import '../state/route_photos_controller.dart';
import 'route_photo_actions.dart';
import 'route_photo_strip.dart';

/// Wires `RoutePhotosController` + `PhotoUploadQueueController` into `RouteDetailScreen`
/// with a compact horizontal filmstrip, dedicated full gallery screen, and Lightbox.
class RoutePhotosSectionConnector extends ConsumerWidget {
  const RoutePhotosSectionConnector({
    super.key,
    required this.route,
    required this.styleJson,
  });

  final SavedRoute route;
  final String styleJson;

  void _openGallery(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            RoutePhotosGalleryScreen(route: route, styleJson: styleJson),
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
      onAddCamera: () =>
          RoutePhotoActions.addFromCamera(context, ref, route.id),
      onAddGallery: () =>
          RoutePhotoActions.addFromGallery(context, ref, route.id),
      onTapPhoto: (idx) => RoutePhotoActions.openLightbox(
        context,
        ref,
        route: route,
        styleJson: styleJson,
        photos: photoState.photos,
        pending: pending,
        imageHeaders: photoState.imageHeaders,
        initialIndex: idx,
      ),
      onTapPending: (item) {
        final idx = photoState.photos.length + pending.indexOf(item);
        RoutePhotoActions.openLightbox(
          context,
          ref,
          route: route,
          styleJson: styleJson,
          photos: photoState.photos,
          pending: pending,
          imageHeaders: photoState.imageHeaders,
          initialIndex: idx,
        );
      },
      onOpenGpxMatch: () =>
          RoutePhotoActions.openGpxMatch(context, ref, route.id),
      onOpenAll: () => _openGallery(context),
    );
  }
}
