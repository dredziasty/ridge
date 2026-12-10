import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';

/// Unified gallery entry displayed inside `PhotoLightboxScreen`.
@immutable
class LightboxPhotoEntry {
  const LightboxPhotoEntry.server(this.photo) : pendingUpload = null;
  const LightboxPhotoEntry.local(this.pendingUpload) : photo = null;

  final RoutePhoto? photo;
  final PendingPhotoUploadItem? pendingUpload;

  String get id => photo?.id ?? pendingUpload!.id;
  GeoCoord? get coord => photo?.coord ?? pendingUpload?.coord;
  bool get isLocal => pendingUpload != null;
}

/// Interactive pinch-to-zoom + double-tap photo stage inside `PhotoLightboxScreen`.
class ZoomablePhotoPage extends StatefulWidget {
  const ZoomablePhotoPage({
    super.key,
    required this.entry,
    required this.imageHeaders,
    required this.onToggleChrome,
  });

  final LightboxPhotoEntry entry;
  final Map<String, String> imageHeaders;
  final VoidCallback onToggleChrome;

  @override
  State<ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<ZoomablePhotoPage> {
  final TransformationController _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleDoubleTapZoom() {
    final currentScale = _transform.value.getMaxScaleOnAxis();
    _transform.value = currentScale > 1.2
        ? Matrix4.identity()
        : Matrix4.diagonal3Values(2.5, 2.5, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onToggleChrome,
      onDoubleTap: _toggleDoubleTapZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1.0,
        maxScale: 4.0,
        child: Center(child: _buildContent()),
      ),
    );
  }

  Widget _buildContent() {
    final pending = widget.entry.pendingUpload;
    if (pending != null) {
      final file = File(pending.localFilePath);
      if (file.existsSync()) return Image.file(file, fit: BoxFit.contain);
      return const Icon(
        Icons.broken_image_outlined,
        size: 40,
        color: RidgePalette.darkInkMuted,
      );
    }

    final photo = widget.entry.photo!;
    if (photo.isProcessing) {
      return const CircularProgressIndicator(
        strokeWidth: 2,
        color: RidgePalette.darkAccent,
      );
    }
    final url = photo.url ?? photo.thumbUrl;
    if (url == null || url.isEmpty) {
      return const Icon(
        Icons.broken_image_outlined,
        size: 40,
        color: RidgePalette.darkInkMuted,
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      httpHeaders: widget.imageHeaders,
      fit: BoxFit.contain,
      placeholder: (_, _) => const CircularProgressIndicator(
        strokeWidth: 2,
        color: RidgePalette.darkAccent,
      ),
      errorWidget: (_, _, _) => const Icon(
        Icons.broken_image_outlined,
        size: 40,
        color: RidgePalette.darkInkMuted,
      ),
    );
  }
}

/// Compact bottom bar action button (`>= 48dp` height) for `PhotoLightboxScreen`.
class LightboxActionButton extends StatelessWidget {
  const LightboxActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? RidgePalette.darkInk;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: fg),
              const SizedBox(height: 4),
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
