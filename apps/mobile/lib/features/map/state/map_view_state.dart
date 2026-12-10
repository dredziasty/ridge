import 'package:flutter/foundation.dart';

import '../../../shared/platform/location_adapter.dart';
import '../model/map_models.dart';

const Object _sentinel = Object();

/// Immutable state owned by `MapViewController`.
@immutable
class MapViewState {
  const MapViewState({
    this.mapConfig,
    this.selectedBasemapId,
    this.showVectorTrails = true,
    this.trackingMode = CameraTrackingMode.free,
    this.locationPermission = LocationPermissionState.unknown,
    this.latestFix,
    this.cameraBearing = 0,
    this.selectedPlace,
    this.activeRouteOverlay,
    this.flyToRequest,
    this.fitBoundsRequest,
    this.isLoadingConfig = false,
    this.configError,
    this.locationNotice,
  });

  final MapConfig? mapConfig;
  final String? selectedBasemapId;
  final bool showVectorTrails;
  final CameraTrackingMode trackingMode;
  final LocationPermissionState locationPermission;
  final LocationFix? latestFix;
  final double cameraBearing;
  final PlaceResult? selectedPlace;
  final MapRouteOverlay? activeRouteOverlay;
  final MapFlyToRequest? flyToRequest;
  final MapFitBoundsRequest? fitBoundsRequest;
  final bool isLoadingConfig;
  final String? configError;
  final String? locationNotice;

  BasemapProvider? get activeBasemap =>
      mapConfig?.resolveBasemap(selectedBasemapId);

  bool get trailsAvailable =>
      mapConfig?.trailsTilesUrl != null &&
      mapConfig!.trailsTilesUrl!.isNotEmpty;

  Map<String, List<BasemapProvider>> get groupedBasemaps {
    final groups = <String, List<BasemapProvider>>{};
    for (final provider in mapConfig?.enabledBasemaps ?? <BasemapProvider>[]) {
      groups
          .putIfAbsent(provider.group, () => <BasemapProvider>[])
          .add(provider);
    }
    return groups;
  }

  MapViewState copyWith({
    Object? mapConfig = _sentinel,
    Object? selectedBasemapId = _sentinel,
    bool? showVectorTrails,
    CameraTrackingMode? trackingMode,
    LocationPermissionState? locationPermission,
    Object? latestFix = _sentinel,
    double? cameraBearing,
    Object? selectedPlace = _sentinel,
    Object? activeRouteOverlay = _sentinel,
    Object? flyToRequest = _sentinel,
    Object? fitBoundsRequest = _sentinel,
    bool? isLoadingConfig,
    Object? configError = _sentinel,
    Object? locationNotice = _sentinel,
  }) {
    return MapViewState(
      mapConfig: identical(mapConfig, _sentinel)
          ? this.mapConfig
          : mapConfig as MapConfig?,
      selectedBasemapId: identical(selectedBasemapId, _sentinel)
          ? this.selectedBasemapId
          : selectedBasemapId as String?,
      showVectorTrails: showVectorTrails ?? this.showVectorTrails,
      trackingMode: trackingMode ?? this.trackingMode,
      locationPermission: locationPermission ?? this.locationPermission,
      latestFix: identical(latestFix, _sentinel)
          ? this.latestFix
          : latestFix as LocationFix?,
      cameraBearing: cameraBearing ?? this.cameraBearing,
      selectedPlace: identical(selectedPlace, _sentinel)
          ? this.selectedPlace
          : selectedPlace as PlaceResult?,
      activeRouteOverlay: identical(activeRouteOverlay, _sentinel)
          ? this.activeRouteOverlay
          : activeRouteOverlay as MapRouteOverlay?,
      flyToRequest: identical(flyToRequest, _sentinel)
          ? this.flyToRequest
          : flyToRequest as MapFlyToRequest?,
      fitBoundsRequest: identical(fitBoundsRequest, _sentinel)
          ? this.fitBoundsRequest
          : fitBoundsRequest as MapFitBoundsRequest?,
      isLoadingConfig: isLoadingConfig ?? this.isLoadingConfig,
      configError: identical(configError, _sentinel)
          ? this.configError
          : configError as String?,
      locationNotice: identical(locationNotice, _sentinel)
          ? this.locationNotice
          : locationNotice as String?,
    );
  }
}
