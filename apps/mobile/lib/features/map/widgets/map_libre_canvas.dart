import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/platform/location_adapter.dart';
import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

/// Default initial camera centered on the Tatra Mountains (Zakopane / Kasprowy Wierch).
const Geographic defaultAlpineCenter = Geographic(lon: 19.95, lat: 49.25);
const double defaultAlpineZoom = 11.0;

/// Input contract passed from `MapScreen` to the map canvas implementation.
@immutable
class MapCanvasProps {
  const MapCanvasProps({
    required this.styleJson,
    required this.trackingMode,
    required this.latestFix,
    required this.selectedPlace,
    this.activeRouteOverlay,
    required this.flyToRequest,
    this.fitBoundsRequest,
    required this.northResetSeq,
    required this.onUserStoppedTracking,
    required this.onCameraBearingChanged,
  });

  final String styleJson;
  final CameraTrackingMode trackingMode;
  final LocationFix? latestFix;
  final PlaceResult? selectedPlace;
  final MapRouteOverlay? activeRouteOverlay;
  final MapFlyToRequest? flyToRequest;
  final MapFitBoundsRequest? fitBoundsRequest;
  final int northResetSeq;
  final VoidCallback onUserStoppedTracking;
  final ValueChanged<double> onCameraBearingChanged;
}

typedef MapCanvasBuilder =
    Widget Function(BuildContext context, MapCanvasProps props);

/// Overridable builder so widget tests can assert map props without a native GL surface.
final mapCanvasBuilderProvider = Provider<MapCanvasBuilder>((ref) {
  return (context, props) => RidgeMapLibreCanvas(props: props);
});

bool get _supportsNativeMapLibre =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// Native MapLibre GL canvas combining raster basemap, vector trails, GPS puck, and place marker.
class RidgeMapLibreCanvas extends StatefulWidget {
  const RidgeMapLibreCanvas({super.key, required this.props});

  final MapCanvasProps props;

  @override
  State<RidgeMapLibreCanvas> createState() => _RidgeMapLibreCanvasState();
}

class _RidgeMapLibreCanvasState extends State<RidgeMapLibreCanvas> {
  final StreamController<UserLocation> _locationController =
      StreamController<UserLocation>.broadcast();
  MapController? _controller;
  int _handledFlySeq = 0;
  int _handledFitSeq = 0;
  int _handledNorthSeq = 0;

  @override
  void initState() {
    super.initState();
    _handledFlySeq = widget.props.flyToRequest?.seq ?? 0;
    _handledFitSeq = widget.props.fitBoundsRequest?.seq ?? 0;
    _handledNorthSeq = widget.props.northResetSeq;
    _pushLocation(widget.props.latestFix);
  }

  @override
  void didUpdateWidget(RidgeMapLibreCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.props.latestFix != oldWidget.props.latestFix) {
      _pushLocation(widget.props.latestFix);
    }

    final flyReq = widget.props.flyToRequest;
    if (flyReq != null && flyReq.seq != _handledFlySeq) {
      _handledFlySeq = flyReq.seq;
      unawaited(_performFlyTo(flyReq));
    }

    final fitReq = widget.props.fitBoundsRequest;
    if (fitReq != null && fitReq.seq != _handledFitSeq) {
      _handledFitSeq = fitReq.seq;
      unawaited(_performFitBounds(fitReq));
    }

    if (widget.props.northResetSeq != _handledNorthSeq) {
      _handledNorthSeq = widget.props.northResetSeq;
      unawaited(_performResetNorth());
    }
  }

  @override
  void dispose() {
    unawaited(_locationController.close());
    super.dispose();
  }

  void _pushLocation(LocationFix? fix) {
    if (fix == null || _locationController.isClosed) return;
    _locationController.add(
      UserLocation(
        position: Geographic(lon: fix.longitude, lat: fix.latitude),
        accuracy: fix.accuracyMeters,
        heading: fix.headingDegrees,
        timestamp: fix.timestamp,
      ),
    );
  }

  Future<void> _performFlyTo(MapFlyToRequest req) async {
    final controller = _controller;
    if (controller == null) return;
    final update = CameraUpdate.position(
      center: Geographic(lon: req.lon, lat: req.lat),
      zoom: req.zoom,
      bearing: req.bearing,
    );
    final disableMotion = mounted && MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      await controller.moveCamera(update);
    } else {
      await controller.animateCamera(
        update,
        animation: const CameraAnimation.fly(
          duration: Duration(milliseconds: 850),
        ),
      );
    }
  }

  Future<void> _performFitBounds(MapFitBoundsRequest req) async {
    final controller = _controller;
    if (controller == null) return;
    final b = req.bounds;
    final update = CameraUpdate.bounds(
      GeoBox(west: b.west, south: b.south, east: b.east, north: b.north),
      padding: const EdgeInsets.fromLTRB(48, 128, 48, 120),
      maxZoom: 15.5,
    );
    final disableMotion = mounted && MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      await controller.moveCamera(update);
    } else {
      await controller.animateCamera(
        update,
        animation: const CameraAnimation.fly(
          duration: Duration(milliseconds: 700),
        ),
      );
    }
  }

  Future<void> _performResetNorth() async {
    final controller = _controller;
    if (controller == null) return;
    const update = CameraUpdate.position(bearing: 0);
    final disableMotion = mounted && MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      await controller.moveCamera(update);
    } else {
      await controller.animateCamera(
        update,
        animation: const CameraAnimation.ease(
          duration: Duration(milliseconds: 220),
        ),
      );
    }
  }

  UserLocationTracking _toTracking(CameraTrackingMode mode) {
    return switch (mode) {
      CameraTrackingMode.free => UserLocationTracking.none,
      CameraTrackingMode.followGps => UserLocationTracking.position,
      CameraTrackingMode.followCompass =>
        UserLocationTracking.positionAndHeading,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    if (!_supportsNativeMapLibre) {
      return ColoredBox(color: tokens.canvas, child: const SizedBox.expand());
    }

    final place = widget.props.selectedPlace;
    final overlay = widget.props.activeRouteOverlay;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayLine = overlay != null && overlay.coords.length >= 2
        ? [for (final c in overlay.coords) Geographic(lon: c.lon, lat: c.lat)]
        : null;
    final markerLayers = <Layer>[
      if (overlayLine != null) ...[
        PolylineLayer(
          id: 'ridge-active-route-casing',
          polylines: [
            Feature<LineString>(geometry: LineString.from(overlayLine)),
          ],
          color: Expression.literal(
            isDark
                ? tokens.canvas.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.92),
          ),
          width: const Expression.literal(7.0),
        ),
        PolylineLayer(
          id: 'ridge-active-route-line',
          polylines: [
            Feature<LineString>(geometry: LineString.from(overlayLine)),
          ],
          color: Expression.literal(tokens.accent),
          width: const Expression.literal(4.0),
        ),
        CircleLayer(
          id: 'ridge-active-route-start',
          points: [Feature<Point>(geometry: Point(overlayLine.first))],
          radius: const Expression.literal(6.0),
          color: Expression.literal(tokens.success),
          strokeWidth: const Expression.literal(2.0),
          strokeColor: Expression.literal(tokens.surface),
        ),
        CircleLayer(
          id: 'ridge-active-route-end',
          points: [Feature<Point>(geometry: Point(overlayLine.last))],
          radius: const Expression.literal(6.0),
          color: Expression.literal(tokens.accent),
          strokeWidth: const Expression.literal(2.0),
          strokeColor: Expression.literal(tokens.surface),
        ),
      ],
      if (place != null)
        MarkerLayer(
          id: 'ridge-selected-place',
          points: [
            Feature<Point>(
              geometry: Point(Geographic(lon: place.lon, lat: place.lat)),
            ),
          ],
          icon: MarkerIcon.iconData(
            Icons.location_on_rounded,
            size: 38,
            color: tokens.accent,
          ),
          iconAnchor: const Expression.literal(IconAnchor.bottom),
          iconAllowOverlap: const Expression.literal(true),
          iconIgnorePlacement: const Expression.literal(true),
        ),
    ];

    return MapLibreMap(
      options: MapOptions(
        style: MapStyle.json(widget.props.styleJson),
        initCamera: const CameraUpdate.position(
          center: defaultAlpineCenter,
          zoom: defaultAlpineZoom,
        ),
        minZoom: 3,
        maxZoom: 20,
      ),
      onMapCreated: (controller) {
        _controller = controller;
        final pending = widget.props.flyToRequest;
        if (pending != null && pending.seq != _handledFlySeq) {
          _handledFlySeq = pending.seq;
          unawaited(_performFlyTo(pending));
        }
        final pendingFit = widget.props.fitBoundsRequest;
        if (pendingFit != null && pendingFit.seq != _handledFitSeq) {
          _handledFitSeq = pendingFit.seq;
          unawaited(_performFitBounds(pendingFit));
        }
      },
      onCameraMove: (event) {
        widget.props.onCameraBearingChanged(event.camera.bearing);
      },
      layers: markerLayers,
      children: [
        UserLocationLayer(
          locations: _locationController.stream,
          tracking: _toTracking(widget.props.trackingMode),
          trackingZoom: 14.5,
          onTrackingChanged: (next) {
            if (next == UserLocationTracking.none) {
              widget.props.onUserStoppedTracking();
            }
          },
          style: UserLocationStyle(
            color: tokens.accent,
            radius: 8,
            showAccuracy: true,
            showHeading: true,
          ),
        ),
      ],
    );
  }
}
