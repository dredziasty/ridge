import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';

/// Square gallery tile for a server-stored route photo (`ready`, `pending/processing`, `failed`).
class ServerPhotoTile extends StatelessWidget {
  const ServerPhotoTile({
    super.key,
    required this.photo,
    required this.imageHeaders,
    required this.onTap,
  });

  final RoutePhoto photo;
  final Map<String, String> imageHeaders;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
      child: Material(
        color: tokens.elevated,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (photo.isProcessing)
                Stack(
                  fit: StackFit.expand,
                  children: [
                    const RidgeSkeletonBox(height: double.infinity),
                    Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tokens.accent,
                        ),
                      ),
                    ),
                  ],
                )
              else if (photo.isFailed || photo.thumbUrl == null)
                Center(
                  child: Icon(
                    photo.isFailed
                        ? Icons.error_outline_rounded
                        : Icons.image_outlined,
                    size: 22,
                    color: photo.isFailed ? tokens.danger : tokens.inkMuted,
                  ),
                )
              else
                CachedNetworkImage(
                  imageUrl: photo.thumbUrl!,
                  httpHeaders: imageHeaders,
                  fit: BoxFit.cover,
                  placeholder: (_, _) =>
                      const RidgeSkeletonBox(height: double.infinity),
                  errorWidget: (_, _, _) => Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      size: 22,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square gallery tile for an offline queued photo awaiting upload.
class PendingPhotoTile extends StatelessWidget {
  const PendingPhotoTile({super.key, required this.item, required this.onTap});

  final PendingPhotoUploadItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final file = File(item.localFilePath);
    final isFailed = item.status == PendingPhotoStatus.failed;

    return ClipRRect(
      borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
      child: Material(
        color: tokens.elevated,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (file.existsSync())
                Image.file(
                  file,
                  fit: BoxFit.cover,
                  cacheWidth: 240,
                  errorBuilder: (_, _, _) => _placeholder(tokens),
                )
              else
                _placeholder(tokens),
              Positioned(
                right: 5,
                bottom: 5,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: isFailed
                        ? tokens.dangerSolid
                        : const Color(0xCC0D1014),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isFailed
                        ? Icons.priority_high_rounded
                        : Icons.cloud_upload_outlined,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _placeholder(RidgeTokens tokens) {
    return Center(
      child: Icon(Icons.photo_outlined, size: 22, color: tokens.inkMuted),
    );
  }
}
