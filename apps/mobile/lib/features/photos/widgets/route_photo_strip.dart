import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';
import 'route_photo_tiles.dart';

/// Clean flat route gallery section for `RouteDetailScreen`.
/// Hidden for read-only viewers when no photos exist; zero decorative badges or helper walls.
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
  });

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

  void _showAddPicker(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => RidgeBottomSheetShell(
        title: 'Dodaj zdjęcia',
        maxHeightFactor: 0.45,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PickerRow(
                icon: Icons.photo_camera_outlined,
                label: 'Zrób zdjęcie aparatem',
                tokens: tokens,
                textTheme: textTheme,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  onAddCamera();
                },
              ),
              const SizedBox(height: 4),
              _PickerRow(
                icon: Icons.photo_library_outlined,
                label: 'Wybierz z galerii',
                tokens: tokens,
                textTheme: textTheme,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  onAddGallery();
                },
              ),
            ],
          ),
        ),
      ),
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
    final showGpxMatch =
        canEdit &&
        photos.any((p) => p.takenAt != null && p.takenAt!.isNotEmpty);

    return RidgeSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
              if (canEdit)
                RidgeGhostButton(
                  label: 'Dodaj',
                  icon: Icons.add_a_photo_outlined,
                  onPressed: () => _showAddPicker(context),
                ),
            ],
          ),
          if (isLoading && totalCount == 0) ...[
            const SizedBox(height: 12),
            const Row(
              children: [
                Expanded(child: RidgeSkeletonBox(height: 92)),
                SizedBox(width: 8),
                Expanded(child: RidgeSkeletonBox(height: 92)),
                SizedBox(width: 8),
                Expanded(child: RidgeSkeletonBox(height: 92)),
              ],
            ),
          ] else if (totalCount == 0) ...[
            const SizedBox(height: 8),
            Text(
              'Brak zdjęć na trasie.',
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ] else ...[
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: totalCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1,
              ),
              itemBuilder: (context, index) {
                if (index < photos.length) {
                  return ServerPhotoTile(
                    photo: photos[index],
                    imageHeaders: imageHeaders,
                    onTap: () => onTapPhoto(index),
                  );
                }
                final pending = pendingUploads[index - photos.length];
                return PendingPhotoTile(
                  item: pending,
                  onTap: () => onTapPending(pending),
                );
              },
            ),
          ],
          if (showGpxMatch) ...[
            const SizedBox(height: 12),
            RidgeSecondaryButton(
              label: isMatchingGpx
                  ? 'Dopasowywanie…'
                  : 'Dopasuj zdjęcia po czasie GPX',
              icon: Icons.schedule_outlined,
              isLoading: isMatchingGpx,
              fullWidth: true,
              onPressed: isMatchingGpx ? null : onOpenGpxMatch,
            ),
          ],
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.icon,
    required this.label,
    required this.tokens,
    required this.textTheme,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final RidgeTokens tokens;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: tokens.inkSecondary),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: textTheme.titleSmall)),
            ],
          ),
        ),
      ),
    );
  }
}
