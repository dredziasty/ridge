import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';

/// Basemap source type matching Ridge backend `BasemapProvider.kind`.
enum BasemapKind { raster, vector }

/// Active camera tracking mode on the mobile map screen.
enum CameraTrackingMode { free, followGps, followCompass }

/// Configured tile basemap provider returned by `GET /tiles/providers`.
@immutable
class BasemapProvider {
  const BasemapProvider({
    required this.id,
    required this.name,
    required this.group,
    required this.kind,
    required this.url,
    required this.tileSize,
    required this.maxZoom,
    required this.attribution,
    required this.enabled,
  });

  final String id;
  final String name;
  final String group;
  final BasemapKind kind;
  final String url;
  final int tileSize;
  final int maxZoom;
  final String attribution;
  final bool enabled;

  @override
  bool operator ==(Object other) {
    return other is BasemapProvider &&
        other.id == id &&
        other.name == name &&
        other.group == group &&
        other.kind == kind &&
        other.url == url &&
        other.tileSize == tileSize &&
        other.maxZoom == maxZoom &&
        other.attribution == attribution &&
        other.enabled == enabled;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    group,
    kind,
    url,
    tileSize,
    maxZoom,
    attribution,
    enabled,
  );
}

/// Complete map configuration returned by `GET /tiles/providers`.
@immutable
class MapConfig {
  const MapConfig({
    required this.basemaps,
    required this.demUrl,
    required this.hikingOverlayUrl,
    required this.mtbOverlayUrl,
    this.trailsTilesUrl,
  });

  final List<BasemapProvider> basemaps;
  final String demUrl;
  final String hikingOverlayUrl;
  final String mtbOverlayUrl;
  final String? trailsTilesUrl;

  List<BasemapProvider> get enabledBasemaps =>
      basemaps.where((b) => b.enabled).toList(growable: false);

  /// Enabled topographic raster basemaps first, then any enabled raster basemap.
  BasemapProvider? resolveBasemap(String? preferredId) {
    final enabled = enabledBasemaps;
    if (enabled.isEmpty) return null;
    if (preferredId != null) {
      for (final item in enabled) {
        if (item.id == preferredId) return item;
      }
    }
    for (final item in enabled) {
      if (item.kind == BasemapKind.raster &&
          (item.id.toLowerCase().contains('freemap') ||
              item.group.toLowerCase().contains('topo'))) {
        return item;
      }
    }
    for (final item in enabled) {
      if (item.kind == BasemapKind.raster) return item;
    }
    return enabled.first;
  }
}

/// Searchable peak, hut, saddle, or mountain locality returned by `/places/*`.
@immutable
class PlaceResult {
  const PlaceResult({
    required this.id,
    required this.name,
    this.altName,
    required this.kind,
    this.elevationM,
    required this.lon,
    required this.lat,
  });

  final String id;
  final String name;
  final String? altName;
  final String kind;
  final int? elevationM;
  final double lon;
  final double lat;

  String get polishKindLabel => placeKindPolishLabel(kind);

  double get defaultFlyZoom => zoomForPlaceKind(kind);

  @override
  bool operator ==(Object other) {
    return other is PlaceResult &&
        other.id == id &&
        other.name == name &&
        other.altName == altName &&
        other.kind == kind &&
        other.elevationM == elevationM &&
        other.lon == lon &&
        other.lat == lat;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, altName, kind, elevationM, lon, lat);
}

/// Response model for `GET /places/search`.
@immutable
class PlaceSearchResult {
  const PlaceSearchResult({required this.items, required this.indexed});

  final List<PlaceResult> items;
  final bool indexed;
}

/// One-shot camera target request dispatched from `MapViewController` to `MapScreen`.
@immutable
class MapFlyToRequest {
  const MapFlyToRequest({
    required this.seq,
    required this.lon,
    required this.lat,
    this.zoom,
    this.bearing,
  });

  final int seq;
  final double lon;
  final double lat;
  final double? zoom;
  final double? bearing;
}

/// One-shot camera fit-bounds request dispatched when displaying a route on `MapScreen`.
@immutable
class MapFitBoundsRequest {
  const MapFitBoundsRequest({required this.seq, required this.bounds});

  final int seq;
  final GeoBounds bounds;
}

/// Active route polyline overlaid on the full-screen `MapScreen` via `"Pokaż na mapie"`.
@immutable
class MapRouteOverlay {
  const MapRouteOverlay({
    required this.routeId,
    required this.name,
    required this.distanceKm,
    required this.coords,
    this.bounds,
  });

  final String routeId;
  final String name;
  final double distanceKm;
  final List<GeoCoord> coords;
  final GeoBounds? bounds;
}

/// Mountain peak, saddle, or hut located along a route (`POST /places/along-route`).
@immutable
class RouteProfilePlace {
  const RouteProfilePlace({
    required this.id,
    required this.name,
    required this.kind,
    this.elevationM,
    required this.lon,
    required this.lat,
    required this.routeDistanceM,
    this.distanceToRouteM = 0,
    this.importance = 0,
    this.priorityRank = 0,
  });

  final String id;
  final String name;
  final String kind;
  final int? elevationM;
  final double lon;
  final double lat;
  final double routeDistanceM;
  final double distanceToRouteM;
  final int importance;
  final int priorityRank;

  String get polishKindLabel => placeKindPolishLabel(kind);

  @override
  bool operator ==(Object other) {
    return other is RouteProfilePlace &&
        other.id == id &&
        other.name == name &&
        other.kind == kind &&
        other.elevationM == elevationM &&
        other.lon == lon &&
        other.lat == lat &&
        other.routeDistanceM == routeDistanceM &&
        other.priorityRank == priorityRank;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    kind,
    elevationM,
    lon,
    lat,
    routeDistanceM,
    priorityRank,
  );
}

/// Polish place-kind labels matching `apps/web/src/features/map/state/placeSearch.svelte.ts`.
String placeKindPolishLabel(String kind) {
  return switch (kind) {
    'peak' => 'Szczyt',
    'saddle' => 'Przełęcz',
    'hut' => 'Schronisko',
    'ridge' => 'Pasmo / Grań',
    'valley' => 'Dolina',
    'lake' => 'Staw / Jezioro',
    'locality' => 'Polana / Miejsce',
    'town' => 'Miejscowość',
    'village' => 'Wieś',
    'parking' => 'Parking',
    _ => kind,
  };
}

/// Recommended zoom level when flying to a searched place.
double zoomForPlaceKind(String kind) {
  return switch (kind) {
    'hut' || 'parking' => 16.0,
    'peak' || 'saddle' || 'locality' => 15.5,
    'lake' => 14.5,
    'valley' => 13.5,
    'ridge' || 'village' => 13.0,
    _ => 12.0,
  };
}
