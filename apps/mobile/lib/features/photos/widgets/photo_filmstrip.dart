import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';
import 'route_photo_tiles.dart';

/// Height-bounded horizontal photo filmstrip clipped inside card insets with
/// scroll-aware edge fades into `tokens.surface` (zero harsh edge clipping).
class PhotoFilmstrip extends StatefulWidget {
  const PhotoFilmstrip({
    super.key,
    required this.photos,
    required this.pendingUploads,
    required this.imageHeaders,
    required this.totalCount,
    required this.tileSize,
    required this.maxPreviewItems,
    required this.onTapPhoto,
    required this.onTapPending,
    required this.onOpenAll,
  });

  final List<RoutePhoto> photos;
  final List<PendingPhotoUploadItem> pendingUploads;
  final Map<String, String> imageHeaders;
  final int totalCount;
  final double tileSize;
  final int maxPreviewItems;
  final ValueChanged<int> onTapPhoto;
  final ValueChanged<PendingPhotoUploadItem> onTapPending;
  final VoidCallback? onOpenAll;

  @override
  State<PhotoFilmstrip> createState() => _PhotoFilmstripState();
}

class _PhotoFilmstripState extends State<PhotoFilmstrip> {
  final ScrollController _controller = ScrollController();
  bool _fadeLeft = false;
  bool _fadeRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncEdges);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncEdges());
  }

  @override
  void didUpdateWidget(covariant PhotoFilmstrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalCount != widget.totalCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncEdges());
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_syncEdges)
      ..dispose();
    super.dispose();
  }

  void _syncEdges() {
    if (!mounted || !_controller.hasClients) return;
    final pos = _controller.position;
    final nextLeft = pos.pixels > 2.0;
    final nextRight = pos.pixels < pos.maxScrollExtent - 2.0;
    if (nextLeft != _fadeLeft || nextRight != _fadeRight) {
      setState(() {
        _fadeLeft = nextLeft;
        _fadeRight = nextRight;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final fadeDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 150);

    final hasOverflowTile =
        widget.onOpenAll != null && widget.totalCount > widget.maxPreviewItems;
    final visiblePhotoTiles = hasOverflowTile
        ? widget.maxPreviewItems
        : widget.totalCount;
    final itemCount = visiblePhotoTiles + (hasOverflowTile ? 1 : 0);
    final hiddenCount = widget.totalCount - visiblePhotoTiles;

    return SizedBox(
      height: widget.tileSize,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _syncEdges();
            return false;
          },
          child: Stack(
            children: [
              ListView.separated(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                itemCount: itemCount,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (hasOverflowTile && index == visiblePhotoTiles) {
                    return _OverflowGalleryTile(
                      remainingCount: hiddenCount,
                      size: widget.tileSize,
                      onTap: widget.onOpenAll!,
                    );
                  }
                  if (index < widget.photos.length) {
                    return SizedBox.square(
                      dimension: widget.tileSize,
                      child: ServerPhotoTile(
                        photo: widget.photos[index],
                        imageHeaders: widget.imageHeaders,
                        onTap: () => widget.onTapPhoto(index),
                      ),
                    );
                  }
                  final pending =
                      widget.pendingUploads[index - widget.photos.length];
                  return SizedBox.square(
                    dimension: widget.tileSize,
                    child: PendingPhotoTile(
                      item: pending,
                      onTap: () => widget.onTapPending(pending),
                    ),
                  );
                },
              ),
              _EdgeFade(
                visible: _fadeLeft,
                alignLeft: true,
                surface: tokens.surface,
                duration: fadeDuration,
              ),
              _EdgeFade(
                visible: _fadeRight,
                alignLeft: false,
                surface: tokens.surface,
                duration: fadeDuration,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EdgeFade extends StatelessWidget {
  const _EdgeFade({
    required this.visible,
    required this.alignLeft,
    required this.surface,
    required this.duration,
  });

  final bool visible;
  final bool alignLeft;
  final Color surface;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: alignLeft ? 0 : null,
      right: alignLeft ? null : 0,
      top: 0,
      bottom: 0,
      width: 20,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: duration,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: alignLeft ? Alignment.centerLeft : Alignment.centerRight,
                end: alignLeft ? Alignment.centerRight : Alignment.centerLeft,
                colors: [
                  surface.withValues(alpha: 0.68),
                  surface.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverflowGalleryTile extends StatelessWidget {
  const _OverflowGalleryTile({
    required this.remainingCount,
    required this.size,
    required this.onTap,
  });

  final int remainingCount;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: 'Zobacz wszystkie zdjęcia, jeszcze $remainingCount',
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: tokens.elevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
            side: BorderSide(color: tokens.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '+$remainingCount',
                    maxLines: 1,
                    style: tokens.telemetryStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: tokens.accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Wszystkie',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
