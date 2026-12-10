import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../shared/db/app_database.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../../map/model/map_models.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';

/// Maps a Drift `CachedRoute` row into a `RouteSummary` domain model.
RouteSummary routeSummaryFromRow(CachedRoute row) {
  var tags = const <String>[];
  try {
    final decoded = jsonDecode(row.tagsJson);
    if (decoded is List<dynamic>) {
      tags = decoded.whereType<String>().toList(growable: false);
    }
  } catch (_) {}

  return RouteSummary(
    id: row.id,
    name: row.name,
    distanceKm: row.distanceKm,
    createdAt: row.createdAt,
    ascentM: row.ascentM,
    tags: tags,
    plannedForPrint: row.plannedForPrint,
    excludeFromStats: row.excludeFromStats,
    printCount: row.printCount,
    thumbnailPath: row.thumbnailPath,
    tripDate: row.tripDate,
    accessRole: parseRouteAccessRole(row.accessRole),
    ownerUsername: row.ownerUsername,
    ownerDisplayName: row.ownerDisplayName,
    sharedWithCount: row.sharedWithCount,
    photoCount: row.photoCount,
    isOfflineReady: row.isOfflineReady,
  );
}

/// Maps a Drift `CachedRoute` row into a `SavedRoute` with cached geometry & elevation.
SavedRoute savedRouteFromRow(CachedRoute row) {
  final summary = routeSummaryFromRow(row);
  var routeCoords = const <GeoCoord>[];
  var waypoints = const <GeoCoord>[];
  String? source;

  final rawGeom = row.geometryJson;
  if (rawGeom != null && rawGeom.isNotEmpty) {
    try {
      final decoded = jsonDecode(rawGeom);
      if (decoded is Map<String, dynamic>) {
        routeCoords = _decodeCoords(decoded['route_coords']);
        waypoints = _decodeCoords(decoded['waypoints']);
        source = decoded['source'] as String?;
      } else if (decoded is List<dynamic>) {
        routeCoords = _decodeCoords(decoded);
      }
    } catch (_) {}
  }

  List<ElevationSample>? elevationProfile;
  final rawElev = row.elevationProfileJson;
  if (rawElev != null && rawElev.isNotEmpty) {
    try {
      final decoded = jsonDecode(rawElev);
      if (decoded is List<dynamic>) {
        final samples = <ElevationSample>[];
        for (final entry in decoded) {
          if (entry is Map<String, dynamic>) {
            final d = entry['distance_m'];
            final e = entry['elevation_m'];
            if (d is num && e is num) {
              samples.add(
                ElevationSample(
                  distanceM: d.toDouble(),
                  elevationM: e.toDouble(),
                ),
              );
            }
          }
        }
        if (samples.isNotEmpty) {
          elevationProfile = samples;
        }
      }
    } catch (_) {}
  }

  return SavedRoute(
    summary: summary,
    waypoints: waypoints,
    routeCoords: routeCoords,
    elevationProfile: elevationProfile,
    source: source,
  );
}

/// Maps a `RouteSummary` domain model into a Drift upsert companion.
CachedRoutesCompanion routeSummaryToCompanion(
  RouteSummary route,
  int photoCount,
) {
  return CachedRoutesCompanion.insert(
    id: route.id,
    name: route.name,
    distanceKm: route.distanceKm,
    ascentM: Value(route.ascentM),
    createdAt: route.createdAt,
    tripDate: Value(route.tripDate),
    tagsJson: Value(jsonEncode(route.tags)),
    plannedForPrint: Value(route.plannedForPrint),
    excludeFromStats: Value(route.excludeFromStats),
    printCount: Value(route.printCount),
    thumbnailPath: Value(route.thumbnailPath),
    accessRole: Value(serializeRouteAccessRole(route.accessRole)),
    ownerUsername: Value(route.ownerUsername),
    ownerDisplayName: Value(route.ownerDisplayName),
    sharedWithCount: Value(route.sharedWithCount),
    photoCount: Value(photoCount),
  );
}

/// Maps a full `SavedRoute` (including geometry and elevation profile) into a Drift companion.
CachedRoutesCompanion savedRouteToDetailCompanion(SavedRoute route) {
  final geomPayload = jsonEncode(<String, Object?>{
    'route_coords': [
      for (final c in route.routeCoords) <double>[c.lon, c.lat],
    ],
    'waypoints': [
      for (final c in route.waypoints) <double>[c.lon, c.lat],
    ],
    if (route.source != null) 'source': route.source,
  });

  final elevPayload = route.elevationProfile != null
      ? jsonEncode([
          for (final s in route.elevationProfile!)
            <String, double>{
              'distance_m': s.distanceM,
              'elevation_m': s.elevationM,
            },
        ])
      : null;

  return routeSummaryToCompanion(
    route.summary,
    route.summary.photoCount,
  ).copyWith(
    geometryJson: Value(geomPayload),
    elevationProfileJson: Value(elevPayload),
  );
}

/// Maps a Drift `RoutePlace` row into `RouteProfilePlace`.
RouteProfilePlace routePlaceFromRow(RoutePlace row) {
  return RouteProfilePlace(
    id: row.placeId,
    name: row.name,
    kind: row.kind,
    elevationM: row.elevationM,
    lon: row.lon,
    lat: row.lat,
    routeDistanceM: row.routeDistanceM,
    priorityRank: row.priorityRank,
  );
}

/// Maps a `RouteProfilePlace` into a Drift `RoutePlacesCompanion`.
RoutePlacesCompanion routePlaceToCompanion(
  String routeId,
  RouteProfilePlace place,
) {
  return RoutePlacesCompanion.insert(
    routeId: routeId,
    placeId: place.id,
    name: place.name,
    kind: place.kind,
    elevationM: Value(place.elevationM),
    lon: place.lon,
    lat: place.lat,
    routeDistanceM: place.routeDistanceM,
    priorityRank: Value(place.priorityRank),
  );
}

List<GeoCoord> _decodeCoords(Object? raw) {
  if (raw is! List<dynamic>) return const <GeoCoord>[];
  final out = <GeoCoord>[];
  for (final pair in raw) {
    if (pair is List<dynamic> && pair.length >= 2) {
      final lon = pair[0];
      final lat = pair[1];
      if (lon is num && lat is num) {
        out.add(GeoCoord(lon: lon.toDouble(), lat: lat.toDouble()));
      }
    }
  }
  return out;
}
