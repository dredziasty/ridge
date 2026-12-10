import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/ui/ui.dart';
import 'route_thumbnail.dart';

/// Input props passed to the route map preview surface.
@immutable
class RouteMapPreviewProps {
  const RouteMapPreviewProps({
    required this.styleJson,
    required this.coords,
    required this.thumbnailPath,
    this.scrubCoord,
    this.routeColor,
  });

  final String styleJson;
  final List<GeoCoord> coords;
  final String? thumbnailPath;
  final GeoCoord? scrubCoord;
  final Color? routeColor;
}

typedef RouteMapPreviewBuilder =
    Widget Function(BuildContext context, RouteMapPreviewProps props);

/// Overridable builder so widget tests can verify `RouteDetailScreen` without a native GL view.
final routeMapPreviewBuilderProvider = Provider<RouteMapPreviewBuilder>((ref) {
  return (context, props) => RouteMapPreview(props: props);
});

bool get _supportsNativeMapLibre =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// Edge-to-edge MapLibre preview fitted to a route's geometry with live elevation scrub marker.
class RouteMapPreview extends StatefulWidget {
  const RouteMapPreview({super.key, required this.props});

  final RouteMapPreviewProps props;

  @override
  State<RouteMapPreview> createState() => _RouteMapPreviewState();
}

class _RouteMapPreviewState extends State<RouteMapPreview> {
  MapController? _controller;
  GeoBounds? _fittedBounds;

  @override
  void didUpdateWidget(RouteMapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextBounds = computeGeoBounds(widget.props.coords);
    if (nextBounds != null && nextBounds != _fittedBounds) {
      unawaited(_fitBounds(nextBounds));
    }
  }

  Future<void> _fitBounds(GeoBounds bounds) async {
    final controller = _controller;
    if (controller == null) return;
    _fittedBounds = bounds;
    final box = _padDegenerateBounds(bounds);
    final update = CameraUpdate.bounds(
      box,
      padding: const EdgeInsets.all(28),
      maxZoom: 15.5,
    );
    final disableMotion = mounted && MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      await controller.moveCamera(update);
    } else {
      await controller.animateCamera(
        update,
        animation: const CameraAnimation.ease(
          duration: Duration(milliseconds: 240),
        ),
      );
    }
  }

  GeoBox _padDegenerateBounds(GeoBounds b) {
    final dLon = (b.east - b.west).abs();
    final dLat = (b.north - b.south).abs();
    const minSpan = 0.004;
    final padLon = dLon < minSpan ? (minSpan - dLon) / 2 : 0.0;
    final padLat = dLat < minSpan ? (minSpan - dLat) / 2 : 0.0;
    return GeoBox(
      west: b.west - padLon,
      south: b.south - padLat,
      east: b.east + padLon,
      north: b.north + padLat,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final coords = widget.props.coords;
    final activeColor = widget.props.routeColor ?? tokens.accent;

    if (coords.length < 2 || !_supportsNativeMapLibre) {
      return _FallbackPreview(
        thumbnailPath: widget.props.thumbnailPath,
        hasCoords: coords.length >= 2,
        routeColor: activeColor,
      );
    }

    final bounds = computeGeoBounds(coords)!;
    final linePoints = [
      for (final c in coords) Geographic(lon: c.lon, lat: c.lat),
    ];
    final routeFeature = Feature<LineString>(
      geometry: LineString.from(linePoints),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final casingColor = isDark
        ? tokens.canvas.withValues(alpha: 0.85)
        : Colors.white.withValues(alpha: 0.92);

    final startPoint = linePoints.first;
    final endPoint = linePoints.last;
    final scrub = widget.props.scrubCoord;

    final layers = <Layer>[
      PolylineLayer(
        id: 'route-preview-casing',
        polylines: [routeFeature],
        color: Expression.literal(casingColor),
        width: const Expression.literal(6.5),
      ),
      PolylineLayer(
        id: 'route-preview-line',
        polylines: [routeFeature],
        color: Expression.literal(activeColor),
        width: const Expression.literal(3.6),
      ),
      CircleLayer(
        id: 'route-preview-start',
        points: [Feature<Point>(geometry: Point(startPoint))],
        radius: const Expression.literal(5.5),
        color: Expression.literal(tokens.success),
        strokeWidth: const Expression.literal(2.0),
        strokeColor: Expression.literal(tokens.surface),
      ),
      CircleLayer(
        id: 'route-preview-end',
        points: [Feature<Point>(geometry: Point(endPoint))],
        radius: const Expression.literal(5.5),
        color: Expression.literal(activeColor),
        strokeWidth: const Expression.literal(2.0),
        strokeColor: Expression.literal(tokens.surface),
      ),
      if (scrub != null)
        CircleLayer(
          id: 'route-preview-scrub',
          points: [
            Feature<Point>(
              geometry: Point(Geographic(lon: scrub.lon, lat: scrub.lat)),
            ),
          ],
          radius: const Expression.literal(7.0),
          color: Expression.literal(activeColor),
          strokeWidth: const Expression.literal(2.5),
          strokeColor: Expression.literal(tokens.ink),
        ),
    ];

    return MapLibreMap(
      options: MapOptions(
        style: MapStyle.json(widget.props.styleJson),
        initCamera: CameraUpdate.bounds(
          _padDegenerateBounds(bounds),
          padding: const EdgeInsets.all(28),
          maxZoom: 15.5,
        ),
        minZoom: 4,
        maxZoom: 18,
        gestures: const MapGestures.none(),
      ),
      onMapCreated: (controller) {
        _controller = controller;
        _fittedBounds = bounds;
      },
      layers: layers,
    );
  }
}

class _FallbackPreview extends StatelessWidget {
  const _FallbackPreview({
    required this.thumbnailPath,
    required this.hasCoords,
    this.routeColor,
  });

  final String? thumbnailPath;
  final bool hasCoords;
  final Color? routeColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      color: tokens.elevated,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RouteThumbnail(
              thumbnailPath: thumbnailPath,
              size: 72,
              highlighted: hasCoords,
              routeColor: routeColor,
            ),
            if (!hasCoords) ...[
              const SizedBox(height: 8),
              Text(
                'Podgląd mapy po wczytaniu śladu',
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
