import 'dart:io';
import 'dart:math' as math;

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

/// Computes a clamped affine transform zooming to [scale] around [focalPoint]
/// inside a [viewportSize] `InteractiveViewer` stage so the tapped point stays
/// anchored under the finger without pushing the photo off-screen.
Matrix4 buildDoubleTapZoomMatrix({
  required Size viewportSize,
  required Offset focalPoint,
  double scale = 2.5,
}) {
  final minTx = math.min(0.0, viewportSize.width * (1.0 - scale));
  final minTy = math.min(0.0, viewportSize.height * (1.0 - scale));
  final tx = (focalPoint.dx * (1.0 - scale)).clamp(minTx, 0.0);
  final ty = (focalPoint.dy * (1.0 - scale)).clamp(minTy, 0.0);
  return Matrix4.identity()
    ..setEntry(0, 0, scale)
    ..setEntry(1, 1, scale)
    ..setEntry(0, 3, tx)
    ..setEntry(1, 3, ty);
}

/// Interactive pinch-to-zoom + double-tap photo stage inside `PhotoLightboxScreen`.
class ZoomablePhotoPage extends StatefulWidget {
  const ZoomablePhotoPage({
    super.key,
    required this.entry,
    required this.imageHeaders,
    required this.onToggleChrome,
    this.onZoomChanged,
  });

  final LightboxPhotoEntry entry;
  final Map<String, String> imageHeaders;
  final VoidCallback onToggleChrome;
  final ValueChanged<bool>? onZoomChanged;

  @override
  State<ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<ZoomablePhotoPage>
    with SingleTickerProviderStateMixin {
  final TransformationController _transform = TransformationController();
  late final AnimationController _zoomAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Animation<Matrix4>? _matrixAnim;
  Offset? _doubleTapLocalPosition;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_syncZoomState);
    _zoomAnim.addListener(() {
      final anim = _matrixAnim;
      if (anim != null) {
        _transform.value = anim.value;
      }
    });
  }

  @override
  void dispose() {
    _transform.removeListener(_syncZoomState);
    _zoomAnim.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _syncZoomState() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.05;
    if (zoomed != _isZoomed) {
      _isZoomed = zoomed;
      widget.onZoomChanged?.call(zoomed);
    }
  }

  void _toggleDoubleTapZoom(Size viewportSize) {
    final currentScale = _transform.value.getMaxScaleOnAxis();
    final focal =
        _doubleTapLocalPosition ??
        Offset(viewportSize.width / 2, viewportSize.height / 2);
    final target = currentScale > 1.2
        ? Matrix4.identity()
        : buildDoubleTapZoomMatrix(
            viewportSize: viewportSize,
            focalPoint: focal,
          );

    if (MediaQuery.disableAnimationsOf(context)) {
      _zoomAnim.stop();
      _transform.value = target;
      return;
    }

    _matrixAnim = Matrix4Tween(
      begin: _transform.value,
      end: target,
    ).animate(CurvedAnimation(parent: _zoomAnim, curve: Curves.easeOutCubic));
    _zoomAnim.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onToggleChrome,
          onDoubleTapDown: (details) =>
              _doubleTapLocalPosition = details.localPosition,
          onDoubleTap: () => _toggleDoubleTapZoom(viewportSize),
          child: InteractiveViewer(
            transformationController: _transform,
            onInteractionStart: (_) => _zoomAnim.stop(),
            minScale: 1.0,
            maxScale: 4.0,
            child: SizedBox.expand(child: Center(child: _buildContent())),
          ),
        );
      },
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
