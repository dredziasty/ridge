import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/ui/ui.dart';

/// Result emitted by [PhotoPinPickerSheet] for manual pin placement or removal.
@immutable
class PhotoPinPickResult {
  const PhotoPinPickResult({this.coord, this.clearLocation = false});

  final GeoCoord? coord;
  final bool clearLocation;
}

/// Modal sheet letting an editor tap on the map to set, move, or clear a photo's pin.
class PhotoPinPickerSheet extends StatefulWidget {
  const PhotoPinPickerSheet({
    super.key,
    required this.styleJson,
    this.initialCoord,
    this.routeCoords = const <GeoCoord>[],
  });

  final String styleJson;
  final GeoCoord? initialCoord;
  final List<GeoCoord> routeCoords;

  @override
  State<PhotoPinPickerSheet> createState() => _PhotoPinPickerSheetState();
}

class _PhotoPinPickerSheetState extends State<PhotoPinPickerSheet> {
  late GeoCoord? _picked = widget.initialCoord;

  bool get _supportsNativeMap =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Geographic _initialCenter() {
    if (_picked != null) {
      return Geographic(lon: _picked!.lon, lat: _picked!.lat);
    }
    if (widget.routeCoords.isNotEmpty) {
      final mid = widget.routeCoords[widget.routeCoords.length ~/ 2];
      return Geographic(lon: mid.lon, lat: mid.lat);
    }
    return const Geographic(lon: 19.95, lat: 49.25);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RidgeBottomSheetShell(
      title: widget.initialCoord != null
          ? 'Zmień pinezkę'
          : 'Przypnij na mapie',
      maxHeightFactor: 0.84,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _picked != null
                        ? '${_picked!.lat.toStringAsFixed(5)}, ${_picked!.lon.toStringAsFixed(5)}'
                        : 'Dotknij mapę, aby ustawić pinezkę',
                    style: _picked != null
                        ? tokens.telemetryStyle(
                            fontSize: 12,
                            color: tokens.inkSecondary,
                          )
                        : textTheme.bodySmall?.copyWith(
                            color: tokens.inkSecondary,
                          ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.elevated,
                    border: Border.all(color: tokens.line),
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                  ),
                  child: _buildMapArea(tokens, isDark),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (widget.initialCoord != null) ...[
                  RidgeDangerButton(
                    label: 'Usuń pin',
                    fullWidth: false,
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(const PhotoPinPickResult(clearLocation: true)),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: RidgePrimaryButton(
                    label: 'Zapisz',
                    icon: Icons.check_rounded,
                    onPressed: _picked != null
                        ? () => Navigator.of(
                            context,
                          ).pop(PhotoPinPickResult(coord: _picked))
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapArea(RidgeTokens tokens, bool isDark) {
    if (!_supportsNativeMap) {
      return Center(
        child: Icon(Icons.location_on_outlined, size: 32, color: tokens.accent),
      );
    }

    final routeLine = widget.routeCoords.length >= 2
        ? [
            for (final c in widget.routeCoords)
              Geographic(lon: c.lon, lat: c.lat),
          ]
        : null;

    final layers = <Layer>[
      if (routeLine != null) ...[
        PolylineLayer(
          id: 'pin-picker-route-casing',
          polylines: [
            Feature<LineString>(geometry: LineString.from(routeLine)),
          ],
          color: Expression.literal(
            isDark
                ? tokens.canvas.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.92),
          ),
          width: const Expression.literal(6.0),
        ),
        PolylineLayer(
          id: 'pin-picker-route-line',
          polylines: [
            Feature<LineString>(geometry: LineString.from(routeLine)),
          ],
          color: Expression.literal(tokens.accent),
          width: const Expression.literal(3.4),
        ),
      ],
      if (_picked != null)
        CircleLayer(
          id: 'pin-picker-point',
          points: [
            Feature<Point>(
              geometry: Point(Geographic(lon: _picked!.lon, lat: _picked!.lat)),
            ),
          ],
          radius: const Expression.literal(9.0),
          color: Expression.literal(tokens.accent),
          strokeWidth: const Expression.literal(3.0),
          strokeColor: Expression.literal(tokens.surface),
        ),
    ];

    return MapLibreMap(
      options: MapOptions(
        style: MapStyle.json(widget.styleJson),
        initCamera: CameraUpdate.position(
          center: _initialCenter(),
          zoom: _picked != null ? 14.5 : 12.5,
        ),
        minZoom: 4,
        maxZoom: 19,
      ),
      onClick: (event) {
        setState(() {
          _picked = GeoCoord(lon: event.point.lon, lat: event.point.lat);
        });
      },
      layers: layers,
    );
  }
}
