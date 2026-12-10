import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../routes/model/route_detail_models.dart';
import '../state/photo_upload_queue.dart';
import '../state/route_photos_controller.dart';
import '../widgets/route_photo_actions.dart';
import '../widgets/route_photo_tiles.dart';

/// Dedicated full-screen lazy photo gallery for browsing large route photo sets
/// without bloating `RouteDetailScreen`. Responsive 3-column phone / 5+ column tablet grid.
class RoutePhotosGalleryScreen extends ConsumerWidget {
  const RoutePhotosGalleryScreen({
    super.key,
    required this.route,
    required this.styleJson,
  });

  final SavedRoute route;
  final String styleJson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoState = ref.watch(routePhotosControllerProvider(route.id));
    final pending = ref.watch(
      photoUploadQueueProvider.select((s) => s.itemsForRoute(route.id)),
    );
    final tokens = context.ridgeTokens;
    final photos = photoState.photos;
    final totalCount = photos.length + pending.length;
    final canEdit = route.canEdit;
    final hasTimestamped =
        canEdit &&
        photos.any((p) => p.takenAt != null && p.takenAt!.isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Flexible(
              child: Text(
                'Zdjęcia',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (totalCount > 0) ...[
              const SizedBox(width: 8),
              Text(
                '$totalCount',
                style: tokens.telemetryStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (hasTimestamped)
            IconButton(
              tooltip: 'Dopasuj zdjęcia po czasie GPX',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: photoState.isMatchingGpx
                  ? null
                  : () =>
                        RoutePhotoActions.openGpxMatch(context, ref, route.id),
              icon: photoState.isMatchingGpx
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: tokens.accent,
                      ),
                    )
                  : Icon(Icons.schedule_outlined, color: tokens.inkSecondary),
            ),
          if (canEdit)
            IconButton(
              tooltip: 'Dodaj zdjęcia',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => RoutePhotoActions.showAddPickerSheet(
                context,
                onAddCamera: () =>
                    RoutePhotoActions.addFromCamera(context, ref, route.id),
                onAddGallery: () =>
                    RoutePhotoActions.addFromGallery(context, ref, route.id),
              ),
              icon: Icon(Icons.add_a_photo_outlined, color: tokens.ink),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(routePhotosControllerProvider(route.id).notifier)
              .refresh(),
          child: totalCount == 0
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.sizeOf(context).height * 0.2),
                    RidgeEmptyState(
                      icon: Icons.photo_library_outlined,
                      title: 'Brak zdjęć',
                      description: canEdit
                          ? 'Dodaj zdjęcia z aparatu lub galerii urządzenia.'
                          : 'Ta trasa nie ma jeszcze zdjęć.',
                      actionLabel: canEdit ? 'Dodaj zdjęcia' : null,
                      onAction: canEdit
                          ? () => RoutePhotoActions.showAddPickerSheet(
                              context,
                              onAddCamera: () =>
                                  RoutePhotoActions.addFromCamera(
                                    context,
                                    ref,
                                    route.id,
                                  ),
                              onAddGallery: () =>
                                  RoutePhotoActions.addFromGallery(
                                    context,
                                    ref,
                                    route.id,
                                  ),
                            )
                          : null,
                    ),
                  ],
                )
              : GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: totalCount,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 150,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                    childAspectRatio: 1,
                  ),
                  itemBuilder: (context, index) {
                    if (index < photos.length) {
                      return ServerPhotoTile(
                        photo: photos[index],
                        imageHeaders: photoState.imageHeaders,
                        onTap: () => RoutePhotoActions.openLightbox(
                          context,
                          ref,
                          route: route,
                          styleJson: styleJson,
                          photos: photos,
                          pending: pending,
                          imageHeaders: photoState.imageHeaders,
                          initialIndex: index,
                        ),
                      );
                    }
                    final item = pending[index - photos.length];
                    return PendingPhotoTile(
                      item: item,
                      onTap: () => RoutePhotoActions.openLightbox(
                        context,
                        ref,
                        route: route,
                        styleJson: styleJson,
                        photos: photos,
                        pending: pending,
                        imageHeaders: photoState.imageHeaders,
                        initialIndex: index,
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
