import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';
import '../widgets/lightbox_photo_stage.dart';
import '../widgets/photo_info_sheet.dart';

export '../widgets/lightbox_photo_stage.dart' show LightboxPhotoEntry;

/// Full-screen pinch-to-zoom swipeable Lightbox on Midnight Basalt (`#0D1014`).
class PhotoLightboxScreen extends StatefulWidget {
  const PhotoLightboxScreen({
    super.key,
    required this.entries,
    required this.initialIndex,
    required this.imageHeaders,
    required this.canEdit,
    this.onShowOnMap,
    this.onEditPin,
    this.onDeletePhoto,
    this.onCancelPending,
  });

  final List<LightboxPhotoEntry> entries;
  final int initialIndex;
  final Map<String, String> imageHeaders;
  final bool canEdit;
  final ValueChanged<GeoCoord>? onShowOnMap;
  final Future<RoutePhoto?> Function(RoutePhoto photo)? onEditPin;
  final Future<bool> Function(RoutePhoto photo)? onDeletePhoto;
  final Future<bool> Function(PendingPhotoUploadItem item)? onCancelPending;

  @override
  State<PhotoLightboxScreen> createState() => _PhotoLightboxScreenState();
}

class _PhotoLightboxScreenState extends State<PhotoLightboxScreen> {
  late List<LightboxPhotoEntry> _entries = List.of(widget.entries);
  late int _index = widget.initialIndex.clamp(
    0,
    widget.entries.isEmpty ? 0 : widget.entries.length - 1,
  );
  late final PageController _pageController = PageController(
    initialPage: _index,
  );
  bool _chromeVisible = true;
  bool _isMutating = false;
  bool _isPageZoomed = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  LightboxPhotoEntry? get _current =>
      _entries.isEmpty ? null : _entries[_index.clamp(0, _entries.length - 1)];

  void _openInfoSheet(LightboxPhotoEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PhotoInfoSheet(
        photo: entry.photo,
        pendingUpload: entry.pendingUpload,
      ),
    );
  }

  Future<void> _handleEditPin(RoutePhoto photo) async {
    if (widget.onEditPin == null || _isMutating) return;
    setState(() => _isMutating = true);
    try {
      final updated = await widget.onEditPin!(photo);
      if (updated != null && mounted) {
        setState(() {
          _entries = [
            for (final e in _entries)
              e.photo?.id == updated.id
                  ? LightboxPhotoEntry.server(updated)
                  : e,
          ];
        });
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _handleDelete(LightboxPhotoEntry entry) async {
    if (_isMutating) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(entry.isLocal ? 'Usunąć z kolejki?' : 'Usunąć zdjęcie?'),
        content: Text(
          entry.isLocal
              ? 'Lokalna kopia zdjęcia zostanie usunięta z kolejki.'
              : 'Zdjęcie zostanie trwale usunięte z trasy.',
        ),
        actions: [
          RidgeGhostButton(
            label: 'Anuluj',
            onPressed: () => Navigator.of(dialogCtx).pop(false),
          ),
          RidgeDangerButton(
            label: 'Usuń',
            fullWidth: false,
            solid: true,
            onPressed: () => Navigator.of(dialogCtx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isMutating = true);
    try {
      final deleted = entry.isLocal
          ? await (widget.onCancelPending?.call(entry.pendingUpload!) ??
                Future.value(false))
          : await (widget.onDeletePhoto?.call(entry.photo!) ??
                Future.value(false));
      if (!deleted || !mounted) return;
      final remaining = _entries.where((e) => e.id != entry.id).toList();
      if (remaining.isEmpty) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _entries = remaining;
        _index = _index.clamp(0, _entries.length - 1);
        _isPageZoomed = false;
      });
      _pageController.jumpToPage(_index);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    if (current == null) {
      return const Scaffold(backgroundColor: RidgePalette.darkCanvas);
    }
    final coord = current.coord;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: RidgeTheme.systemOverlayStyle(Brightness.dark),
      child: Scaffold(
        backgroundColor: RidgePalette.darkCanvas,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              physics: _isPageZoomed
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: _entries.length,
              onPageChanged: (idx) => setState(() {
                _index = idx;
                _isPageZoomed = false;
              }),
              itemBuilder: (context, idx) => ZoomablePhotoPage(
                key: ValueKey(_entries[idx].id),
                entry: _entries[idx],
                imageHeaders: widget.imageHeaders,
                onToggleChrome: () =>
                    setState(() => _chromeVisible = !_chromeVisible),
                onZoomChanged: (zoomed) {
                  if (idx == _index && zoomed != _isPageZoomed) {
                    setState(() => _isPageZoomed = zoomed);
                  }
                },
              ),
            ),
            if (_chromeVisible) ...[
              _buildTopBar(current),
              _buildBottomBar(current, coord),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(LightboxPhotoEntry current) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xCC0D1014), Color(0x000D1014)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Wróć',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: RidgePalette.darkInk,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_index + 1} / ${_entries.length}',
                  style: RidgeTokens.dark.telemetryStyle(
                    fontSize: 13,
                    color: RidgePalette.darkInk,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Szczegóły',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => _openInfoSheet(current),
                  icon: const Icon(
                    Icons.info_outline_rounded,
                    color: RidgePalette.darkInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(LightboxPhotoEntry current, GeoCoord? coord) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xDD0D1014), Color(0x000D1014)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (coord != null && widget.onShowOnMap != null)
                  LightboxActionButton(
                    icon: Icons.location_on_outlined,
                    label: 'Mapa',
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onShowOnMap!(coord);
                    },
                  ),
                if (widget.canEdit &&
                    !current.isLocal &&
                    widget.onEditPin != null)
                  LightboxActionButton(
                    icon: Icons.edit_location_alt_outlined,
                    label: coord != null ? 'Zmień pin' : 'Przypnij',
                    onTap: _isMutating
                        ? null
                        : () => _handleEditPin(current.photo!),
                  ),
                if ((widget.canEdit &&
                        !current.isLocal &&
                        widget.onDeletePhoto != null) ||
                    (current.isLocal && widget.onCancelPending != null))
                  LightboxActionButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Usuń',
                    color: RidgePalette.darkDanger,
                    onTap: _isMutating ? null : () => _handleDelete(current),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
