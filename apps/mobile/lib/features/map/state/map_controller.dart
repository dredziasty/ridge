import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/platform/location_adapter.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../api/places_api.dart';
import '../api/tiles_api.dart';
import '../model/map_models.dart';
import 'map_view_state.dart';

export 'map_view_state.dart';

const String _basemapPrefKey = 'ridge_map_basemap_id';
const String _trailsOverlayPrefKey = 'ridge_map_show_vector_trails';

final mapControllerProvider = NotifierProvider<MapViewController, MapViewState>(
  MapViewController.new,
);

/// Manages basemap selection, vector trails toggle, GPS/compass tracking, and fly-to navigation.
class MapViewController extends Notifier<MapViewState> {
  StreamSubscription<LocationFix>? _fixSub;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  int _flySeq = 0;
  bool _initialized = false;

  @override
  MapViewState build() {
    ref.onDispose(() {
      unawaited(_fixSub?.cancel());
      _fixSub = null;
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      final becameAuthenticated =
          prev?.status != AuthStatus.authenticated &&
          next.status == AuthStatus.authenticated;
      final reconnectedOnline =
          next.status == AuthStatus.authenticated &&
          prev?.connectionMode != ConnectionMode.online &&
          next.connectionMode == ConnectionMode.online;
      if (becameAuthenticated || reconnectedOnline) {
        unawaited(loadMapConfig());
      } else if (next.status == AuthStatus.unauthenticated) {
        unawaited(_fixSub?.cancel());
        _fixSub = null;
        state = const MapViewState();
      }
    });

    if (!_initialized) {
      _initialized = true;
      _realtimeSub = ref.read(realtimeClientProvider).events.listen((event) {
        if (event is RealtimeMapConfigChangedEvent ||
            event is RealtimeResyncEvent) {
          unawaited(loadMapConfig());
        }
      });
      unawaited(Future.microtask(_hydrateAndLoad));
    }

    return const MapViewState();
  }

  Future<void> _hydrateAndLoad() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      final savedBasemap = prefs.getString(_basemapPrefKey);
      final savedTrails = prefs.getBool(_trailsOverlayPrefKey);
      state = state.copyWith(
        selectedBasemapId: savedBasemap,
        showVectorTrails: savedTrails ?? true,
      );
    } catch (_) {
      // Proceed with defaults if SharedPreferences fails.
    }

    try {
      final cachedJson = await ref.read(routesDaoProvider).loadMapConfigJson();
      final cachedConfig = tryDecodeMapConfigCache(cachedJson);
      if (cachedConfig != null && ref.mounted && state.mapConfig == null) {
        final resolved = cachedConfig.resolveBasemap(state.selectedBasemapId);
        state = state.copyWith(
          mapConfig: cachedConfig,
          selectedBasemapId: resolved?.id ?? state.selectedBasemapId,
        );
      }
    } catch (_) {}

    if (!ref.mounted) return;
    if (ref.read(authControllerProvider).status == AuthStatus.authenticated) {
      await loadMapConfig();
    }
  }

  Future<void> loadMapConfig() async {
    if (state.isLoadingConfig) return;
    state = state.copyWith(isLoadingConfig: true, configError: null);
    try {
      final config = await ref.read(tilesApiProvider).fetchMapConfig();
      final resolved = config.resolveBasemap(state.selectedBasemapId);
      state = state.copyWith(
        mapConfig: config,
        selectedBasemapId: resolved?.id ?? state.selectedBasemapId,
        isLoadingConfig: false,
        configError: null,
      );
      unawaited(
        ref
            .read(routesDaoProvider)
            .saveMapConfigJson(encodeMapConfigCache(config))
            .catchError((_) {}),
      );
    } on ApiError catch (err) {
      state = state.copyWith(
        isLoadingConfig: false,
        configError: err.userMessage,
      );
    } catch (_) {
      state = state.copyWith(
        isLoadingConfig: false,
        configError: 'Nie udało się wczytać konfiguracji mapy.',
      );
    }
  }

  Future<void> selectBasemap(String basemapId) async {
    state = state.copyWith(selectedBasemapId: basemapId);
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setString(_basemapPrefKey, basemapId);
    } catch (_) {}
  }

  Future<void> setShowVectorTrails(bool visible) async {
    state = state.copyWith(showVectorTrails: visible);
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setBool(_trailsOverlayPrefKey, visible);
    } catch (_) {}
  }

  /// Cycles GPS camera tracking: `free -> followGps -> followCompass -> free`.
  Future<void> cycleTrackingMode() async {
    final nextMode = switch (state.trackingMode) {
      CameraTrackingMode.free => CameraTrackingMode.followGps,
      CameraTrackingMode.followGps => CameraTrackingMode.followCompass,
      CameraTrackingMode.followCompass => CameraTrackingMode.free,
    };

    if (nextMode == CameraTrackingMode.free) {
      state = state.copyWith(
        trackingMode: CameraTrackingMode.free,
        locationNotice: null,
      );
      return;
    }

    final ok = await _ensureLocationStarted(pendingMode: nextMode);
    if (!ok) return;

    final fix = state.latestFix;
    if (fix != null) {
      _emitFlyTo(
        lon: fix.longitude,
        lat: fix.latitude,
        zoom: 14.5,
        bearing: nextMode == CameraTrackingMode.followCompass
            ? fix.headingDegrees
            : 0,
      );
    }
  }

  /// Resets map bearing to north (0°), or switches out of compass-follow mode.
  void resetNorth() {
    final nextTracking = state.trackingMode == CameraTrackingMode.followCompass
        ? CameraTrackingMode.followGps
        : state.trackingMode;
    state = state.copyWith(trackingMode: nextTracking, cameraBearing: 0);
  }

  void onUserGestureStoppedTracking() {
    if (state.trackingMode == CameraTrackingMode.free) return;
    state = state.copyWith(trackingMode: CameraTrackingMode.free);
  }

  void onCameraBearingChanged(double bearing) {
    if ((state.cameraBearing - bearing).abs() < 0.5) return;
    state = state.copyWith(cameraBearing: bearing);
  }

  void selectPlace(PlaceResult place) {
    state = state.copyWith(
      selectedPlace: place,
      trackingMode: CameraTrackingMode.free,
    );
    _emitFlyTo(lon: place.lon, lat: place.lat, zoom: place.defaultFlyZoom);
    unawaited(
      ref.read(placesApiProvider).recordRecentPlace(place).catchError((_) {}),
    );
  }

  void clearSelectedPlace() {
    if (state.selectedPlace == null) return;
    state = state.copyWith(selectedPlace: null);
  }

  /// Displays a saved route polyline on the full-screen map and fits the camera to its bounds.
  void showRouteOverlay(MapRouteOverlay overlay) {
    _flySeq++;
    state = state.copyWith(
      activeRouteOverlay: overlay,
      trackingMode: CameraTrackingMode.free,
      fitBoundsRequest: overlay.bounds != null
          ? MapFitBoundsRequest(seq: _flySeq, bounds: overlay.bounds!)
          : state.fitBoundsRequest,
    );
  }

  void clearRouteOverlay() {
    if (state.activeRouteOverlay == null) return;
    state = state.copyWith(activeRouteOverlay: null);
  }

  /// Centers the map on a specific coordinate (e.g. nearest trail point when off-route).
  void flyToCoord(GeoCoord coord, {double zoom = 15.5}) {
    state = state.copyWith(trackingMode: CameraTrackingMode.free);
    _emitFlyTo(lon: coord.lon, lat: coord.lat, zoom: zoom);
  }

  void dismissLocationNotice() {
    if (state.locationNotice == null) return;
    state = state.copyWith(locationNotice: null);
  }

  Future<void> openPermissionSettings() async {
    final adapter = ref.read(locationAdapterProvider);
    if (state.locationPermission == LocationPermissionState.serviceDisabled) {
      await adapter.openLocationSettings();
    } else {
      await adapter.openAppSettings();
    }
  }

  Future<bool> _ensureLocationStarted({
    required CameraTrackingMode pendingMode,
  }) async {
    final adapter = ref.read(locationAdapterProvider);
    final permission = await adapter.requestPermission();
    state = state.copyWith(locationPermission: permission);

    switch (permission) {
      case LocationPermissionState.granted:
        state = state.copyWith(trackingMode: pendingMode, locationNotice: null);
        _startFixSubscription(adapter);
        if (state.latestFix == null) {
          final fix = await adapter.getCurrentFix();
          if (fix != null) {
            state = state.copyWith(latestFix: fix);
          }
        }
        return true;
      case LocationPermissionState.serviceDisabled:
        state = state.copyWith(
          trackingMode: CameraTrackingMode.free,
          locationNotice:
              'Usługi lokalizacji (GPS) są wyłączone na urządzeniu.',
        );
        return false;
      case LocationPermissionState.denied:
        state = state.copyWith(
          trackingMode: CameraTrackingMode.free,
          locationNotice: 'Brak uprawnień do lokalizacji GPS.',
        );
        return false;
      case LocationPermissionState.deniedForever:
        state = state.copyWith(
          trackingMode: CameraTrackingMode.free,
          locationNotice:
              'Uprawnienie lokalizacji zablokowane — włącz je w ustawieniach aplikacji.',
        );
        return false;
      case LocationPermissionState.unknown:
        return false;
    }
  }

  void _startFixSubscription(LocationAdapter adapter) {
    if (_fixSub != null) return;
    _fixSub = adapter.watchFixes().listen((fix) {
      state = state.copyWith(latestFix: fix);
    }, onError: (_) {});
  }

  void _emitFlyTo({
    required double lon,
    required double lat,
    double? zoom,
    double? bearing,
  }) {
    _flySeq++;
    state = state.copyWith(
      flyToRequest: MapFlyToRequest(
        seq: _flySeq,
        lon: lon,
        lat: lat,
        zoom: zoom,
        bearing: bearing,
      ),
    );
  }
}
