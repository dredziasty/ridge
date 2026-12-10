import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';
import 'photo_filmstrip.dart';
import 'route_photo_actions.dart';

/// Compact single-row horizontal photo filmstrip for `RouteDetailScreen`.
/// Strictly height-bounded regardless of photo count so offline map download
/// and route management actions stay immediately reachable; opens the full
/// lazy grid gallery when a route holds many photos.
class RoutePhotoStrip extends StatelessWidget {
  const RoutePhotoStrip({
    super.key,
    required this.photos,
    required this.pendingUploads,
    required this.imageHeaders,
    required this.canEdit,
    required this.isLoading,
    required this.isMatchingGpx,
    required this.onAddCamera,
    required this.onAddGallery,
    required this.onTapPhoto,
    required this.onTapPending,
    required this.onOpenGpxMatch,
    this.onOpenAll,
  });

  static const int maxPreviewItems = 12;
  static const double _tileSize = 104.0;

  final List<RoutePhoto> photos;
  final List<PendingPhotoUploadItem> pendingUploads;
  final Map<String, String> imageHeaders;
  final bool canEdit;
  final bool isLoading;
  final bool isMatchingGpx;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;
  final ValueChanged<int> onTapPhoto;
  final ValueChanged<PendingPhotoUploadItem> onTapPending;
  final VoidCallback onOpenGpxMatch;
  final VoidCallback? onOpenAll;

  void _showAddPicker(BuildContext context) {
    RoutePhotoActions.showAddPickerSheet(
      context,
      onAddCamera: onAddCamera,
      onAddGallery: onAddGallery,
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = photos.length + pendingUploads.length;
    if (!isLoading && totalCount == 0 && !canEdit) {
      return const SizedBox.shrink();
    }

    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    // Exception-only inline GPX match button: show on RouteDetailScreen only when
    // unlocated photos with EXIF timestamps actually exist. Full gallery AppBar
    // always exposes GPX matching for editors whenever any photo has takenAt.
    final hasUnlocatedTimestamped =
        canEdit &&
        photos.any(
          (p) => !p.hasLocation && p.takenAt != null && p.takenAt!.isNotEmpty,
        );
    final showAllAction = onOpenAll != null && totalCount > 3;

    return RidgeSectionSurface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(
              children: [
                Text('Zdjęcia', style: textTheme.titleMedium),
                if (totalCount > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    '$totalCount',
                    style: tokens.telemetryStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
                const Spacer(),
                if (canEdit && totalCount == 0)
                  RidgeGhostButton(
                    label: 'Dodaj',
                    icon: Icons.add_a_photo_outlined,
                    onPressed: () => _showAddPicker(context),
                  )
                else ...[
                  if (canEdit)
                    IconButton(
                      tooltip: 'Dodaj zdjęcia',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => _showAddPicker(context),
                      icon: Icon(
                        Icons.add_a_photo_outlined,
                        size: 20,
                        color: tokens.inkSecondary,
                      ),
                    ),
                  if (showAllAction)
                    TextButton(
                      onPressed: onOpenAll,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: tokens.accent,
                        textStyle: textTheme.labelMedium,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Wszystkie'),
                          SizedBox(width: 2),
                          Icon(Icons.chevron_right_rounded, size: 18),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (isLoading && totalCount == 0)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: _tileSize,
                    child: RidgeSkeletonBox(height: _tileSize),
                  ),
                  SizedBox(width: 8),
                  SizedBox.square(
                    dimension: _tileSize,
                    child: RidgeSkeletonBox(height: _tileSize),
                  ),
                  SizedBox(width: 8),
                  Expanded(child: RidgeSkeletonBox(height: _tileSize)),
                ],
              ),
            )
          else if (totalCount == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
              child: Text(
                'Brak zdjęć na trasie.',
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: PhotoFilmstrip(
                photos: photos,
                pendingUploads: pendingUploads,
                imageHeaders: imageHeaders,
                totalCount: totalCount,
                tileSize: _tileSize,
                maxPreviewItems: maxPreviewItems,
                onTapPhoto: onTapPhoto,
                onTapPending: onTapPending,
                onOpenAll: onOpenAll,
              ),
            ),
          if (hasUnlocatedTimestamped)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: RidgeSecondaryButton(
                label: isMatchingGpx
                    ? 'Dopasowywanie…'
                    : 'Dopasuj zdjęcia po czasie GPX',
                icon: Icons.schedule_outlined,
                isLoading: isMatchingGpx,
                fullWidth: true,
                onPressed: isMatchingGpx ? null : onOpenGpxMatch,
              ),
            ),
        ],
      ),
    );
  }
}
