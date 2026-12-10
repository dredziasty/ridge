import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';

/// Builds an interactive MapLibre [WidgetLayer] displaying framed circular photo pins
/// (with >= 48x48 dp tap targets) for geotagged route photos and local offline captures.
Widget buildPhotoPinLayer({
  required List<MapPhotoPin> pins,
  required Map<String, String> imageHeaders,
  required ValueChanged<MapPhotoPin> onTapPin,
}) {
  return WidgetLayer(
    allowInteraction: true,
    markers: [
      for (final pin in pins)
        Marker(
          point: Geographic(lon: pin.coord.lon, lat: pin.coord.lat),
          size: const Size(48, 48),
          alignment: Alignment.center,
          child: _PhotoMapPinWidget(
            pin: pin,
            imageHeaders: imageHeaders,
            onTap: () => onTapPin(pin),
          ),
        ),
    ],
  );
}

class _PhotoMapPinWidget extends StatelessWidget {
  const _PhotoMapPinWidget({
    required this.pin,
    required this.imageHeaders,
    required this.onTap,
  });

  final MapPhotoPin pin;
  final Map<String, String> imageHeaders;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final borderColor = pin.isLocalPending ? tokens.info : Colors.white;

    return Semantics(
      button: true,
      label: 'Zdjęcie na mapie',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: SizedBox(
            width: 36,
            height: 36,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipOval(
                    child: ColoredBox(
                      color: tokens.elevated,
                      child: SizedBox.expand(child: _buildPinThumb(tokens)),
                    ),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: borderColor, width: 2.5),
                      ),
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

  Widget _buildPinThumb(RidgeTokens tokens) {
    final pending = pin.pendingUpload;
    if (pending != null) {
      final file = File(pending.localFilePath);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          cacheWidth: 144,
          errorBuilder: (_, _, _) => _fallbackGlyph(tokens),
        );
      }
      return _fallbackGlyph(tokens);
    }

    final thumbUrl = pin.routePhoto?.thumbUrl;
    if (thumbUrl != null && thumbUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: thumbUrl,
        httpHeaders: imageHeaders,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        memCacheWidth: 144,
        placeholder: (_, _) => _fallbackGlyph(tokens),
        errorWidget: (_, _, _) => _fallbackGlyph(tokens),
      );
    }
    return _fallbackGlyph(tokens);
  }

  Widget _fallbackGlyph(RidgeTokens tokens) {
    return Center(
      child: Icon(
        Icons.photo_camera_outlined,
        size: 16,
        color: tokens.inkSecondary,
      ),
    );
  }
}
