import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/platform/location_adapter.dart';
import '../../../shared/ui/ui.dart';
import '../../photos/model/photo_models.dart';
import '../../photos/widgets/photo_pin_layer.dart';
import '../model/map_models.dart';
import 'map_overlay_layers.dart';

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
    this.recordedTrackCoords = const <GeoCoord>[],
    this.plannedRouteCoords = const <GeoCoord>[],
    this.plannedWaypoints = const <GeoCoord>[],
    this.displayRouteColor,
    this.planningRouteColor,
    this.photoPins = const <MapPhotoPin>[],
    this.photoImageHeaders = const <String, String>{},
    this.onTapPhotoPin,
    this.onMapTap,
    this.onMapLongPress,
    this.navScrubCoord,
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
  final List<GeoCoord> recordedTrackCoords;
  final List<GeoCoord> plannedRouteCoords;
  final List<GeoCoord> plannedWaypoints;
  final Color? displayRouteColor;
  final Color? planningRouteColor;
  final List<MapPhotoPin> photoPins;
  final Map<String, String> photoImageHeaders;
  final ValueChanged<MapPhotoPin>? onTapPhotoPin;
  final ValueChanged<GeoCoord>? onMapTap;
  final ValueChanged<GeoCoord>? onMapLongPress;
  final GeoCoord? navScrubCoord;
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

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final markerLayers = buildMapOverlayLayers(
      tokens: tokens,
      isDark: isDark,
      activeRouteOverlay: widget.props.activeRouteOverlay,
      recordedTrackCoords: widget.props.recordedTrackCoords,
      plannedRouteCoords: widget.props.plannedRouteCoords,
      plannedWaypoints: widget.props.plannedWaypoints,
      navScrubCoord: widget.props.navScrubCoord,
      selectedPlace: widget.props.selectedPlace,
      displayRouteColor: widget.props.displayRouteColor,
      planningRouteColor: widget.props.planningRouteColor,
    );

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
      onClick: widget.props.onMapTap != null
          ? (event) => widget.props.onMapTap!(
              GeoCoord(lon: event.point.lon, lat: event.point.lat),
            )
          : null,
      onLongClick: widget.props.onMapLongPress != null
          ? (event) => widget.props.onMapLongPress!(
              GeoCoord(lon: event.point.lon, lat: event.point.lat),
            )
          : null,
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
        if (widget.props.photoPins.isNotEmpty &&
            widget.props.onTapPhotoPin != null)
          buildPhotoPinLayer(
            pins: widget.props.photoPins,
            imageHeaders: widget.props.photoImageHeaders,
            onTapPin: widget.props.onTapPhotoPin!,
          ),
      ],
    );
  }
}
