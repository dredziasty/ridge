import '../../../shared/api/api_error.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';

/// Explicit wire DTO for `GET /routes` entries (`RouteSummary`).
class RouteSummaryDto {
  const RouteSummaryDto({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.createdAt,
    required this.ascentM,
    required this.tags,
    required this.plannedForPrint,
    required this.excludeFromStats,
    required this.printCount,
    required this.thumbnailPath,
    required this.tripDate,
    required this.accessRole,
    required this.ownerUsername,
    required this.ownerDisplayName,
    required this.sharedWithCount,
  });

  factory RouteSummaryDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final distanceKm = json['distance_km'];
    final createdAt = json['created_at'];
    if (id is! String ||
        name is! String ||
        distanceKm is! num ||
        createdAt is! String) {
      throw const InvalidResponseApiError(
        message: 'Invalid route summary payload',
      );
    }
    final rawTags = json['tags'];
    final tags = rawTags is List<dynamic>
        ? rawTags.whereType<String>().toList(growable: false)
        : const <String>[];

    return RouteSummaryDto(
      id: id,
      name: name,
      distanceKm: distanceKm.toDouble(),
      createdAt: createdAt,
      ascentM: (json['ascent_m'] as num?)?.toDouble(),
      tags: tags,
      plannedForPrint: json['planned_for_print'] as bool? ?? false,
      excludeFromStats: json['exclude_from_stats'] as bool? ?? false,
      printCount: (json['print_count'] as num?)?.toInt() ?? 0,
      thumbnailPath: json['thumbnail_path'] as String?,
      tripDate: json['trip_date'] as String?,
      accessRole: json['access_role'] as String? ?? 'owner',
      ownerUsername: json['owner_username'] as String? ?? '',
      ownerDisplayName: json['owner_display_name'] as String? ?? '',
      sharedWithCount: (json['shared_with_count'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final double distanceKm;
  final String createdAt;
  final double? ascentM;
  final List<String> tags;
  final bool plannedForPrint;
  final bool excludeFromStats;
  final int printCount;
  final String? thumbnailPath;
  final String? tripDate;
  final String accessRole;
  final String ownerUsername;
  final String ownerDisplayName;
  final int sharedWithCount;

  RouteSummary toDomain() {
    return RouteSummary(
      id: id,
      name: name,
      distanceKm: distanceKm,
      createdAt: createdAt,
      ascentM: ascentM,
      tags: tags,
      plannedForPrint: plannedForPrint,
      excludeFromStats: excludeFromStats,
      printCount: printCount,
      thumbnailPath: thumbnailPath,
      tripDate: tripDate,
      accessRole: parseRouteAccessRole(accessRole),
      ownerUsername: ownerUsername,
      ownerDisplayName: ownerDisplayName,
      sharedWithCount: sharedWithCount,
    );
  }
}

/// Explicit wire DTO for `GET /routes/{id}` (`SavedRoute`).
class SavedRouteDto {
  const SavedRouteDto({
    required this.summary,
    required this.waypoints,
    required this.routeCoords,
    required this.elevationProfile,
    required this.source,
  });

  factory SavedRouteDto.fromJson(Map<String, dynamic> json) {
    final summary = RouteSummaryDto.fromJson(json);
    final waypoints = _parseCoordList(json['waypoints']);
    final routeCoords = _parseCoordList(json['route_coords']);
    final elevationProfile = _parseElevationProfile(json['elevation_profile']);

    return SavedRouteDto(
      summary: summary,
      waypoints: waypoints,
      routeCoords: routeCoords,
      elevationProfile: elevationProfile,
      source: json['source'] as String?,
    );
  }

  final RouteSummaryDto summary;
  final List<GeoCoord> waypoints;
  final List<GeoCoord> routeCoords;
  final List<ElevationSample>? elevationProfile;
  final String? source;

  SavedRoute toDomain() {
    return SavedRoute(
      summary: summary.toDomain(),
      waypoints: waypoints,
      routeCoords: routeCoords,
      elevationProfile: elevationProfile,
      source: source,
    );
  }
}

/// Explicit wire DTO for `GET /routes/photo-counts`.
class RoutePhotoCountDto {
  const RoutePhotoCountDto({required this.routeId, required this.count});

  factory RoutePhotoCountDto.fromJson(Map<String, dynamic> json) {
    final routeId = json['route_id'];
    final count = json['count'];
    if (routeId is! String || count is! num) {
      throw const InvalidResponseApiError(
        message: 'Invalid route photo count payload',
      );
    }
    return RoutePhotoCountDto(routeId: routeId, count: count.toInt());
  }

  final String routeId;
  final int count;
}

/// Explicit wire DTO for `GET /routes/{id}/shares` and `POST /routes/{id}/shares`.
class RouteShareDto {
  const RouteShareDto({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.permission,
    required this.createdAt,
  });

  factory RouteShareDto.fromJson(Map<String, dynamic> json) {
    final userId = json['user_id'];
    final username = json['username'];
    final permission = json['permission'];
    if (userId is! String || username is! String || permission is! String) {
      throw const InvalidResponseApiError(
        message: 'Invalid route share payload',
      );
    }
    return RouteShareDto(
      userId: userId,
      username: username,
      displayName: json['display_name'] as String? ?? '',
      permission: permission,
      createdAt: json['created_at'] as String? ?? '',
    );
  }

  final String userId;
  final String username;
  final String displayName;
  final String permission;
  final String createdAt;

  RouteShare toDomain() {
    return RouteShare(
      userId: userId,
      username: username,
      displayName: displayName,
      permission: parseRouteSharePermission(permission),
      createdAt: createdAt,
    );
  }
}

/// Explicit wire DTO for `GET /users` (`PeerUserDto`).
class PeerUserDto {
  const PeerUserDto({
    required this.id,
    required this.username,
    required this.displayName,
  });

  factory PeerUserDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final username = json['username'];
    if (id is! String || username is! String) {
      throw const InvalidResponseApiError(message: 'Invalid peer user payload');
    }
    return PeerUserDto(
      id: id,
      username: username,
      displayName: json['display_name'] as String? ?? '',
    );
  }

  final String id;
  final String username;
  final String displayName;

  PeerUser toDomain() {
    return PeerUser(id: id, username: username, displayName: displayName);
  }
}

/// Explicit request DTO for `POST /routes` (GPS recordings and GPX imports).
/// Sends `source: "gpx"` and `elevation_profile: null` so `apps/server` computes
/// authoritative GUGiK/Terrarium DEM elevation and the SVG route thumbnail.
class CreateRouteRequestDto {
  const CreateRouteRequestDto({
    required this.name,
    required this.distanceKm,
    required this.waypoints,
    required this.routeCoords,
    this.elevationProfile,
    this.source = 'gpx',
    this.trackTimestamps,
    this.tags = const <String>[],
    this.plannedForPrint = false,
    this.tripDate,
  });

  final String name;
  final double distanceKm;
  final List<GeoCoord> waypoints;
  final List<GeoCoord> routeCoords;
  final List<ElevationSample>? elevationProfile;
  final String source;
  final List<int?>? trackTimestamps;
  final List<String> tags;
  final bool plannedForPrint;
  final String? tripDate;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'name': name,
      'distance_km': distanceKm,
      'waypoints': [
        for (final w in waypoints) <double>[w.lon, w.lat],
      ],
      'route_coords': [
        for (final c in routeCoords) <double>[c.lon, c.lat],
      ],
      'elevation_profile': elevationProfile
          ?.map(
            (e) => <String, double>{
              'distance_m': e.distanceM,
              'elevation_m': e.elevationM,
            },
          )
          .toList(growable: false),
      'source': source,
      'track_timestamps': trackTimestamps,
      'tags': tags,
      'planned_for_print': plannedForPrint,
      'trip_date': tripDate,
    };
  }
}

List<GeoCoord> _parseCoordList(Object? raw) {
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

List<ElevationSample>? _parseElevationProfile(Object? raw) {
  if (raw is! List<dynamic>) return null;
  final out = <ElevationSample>[];
  for (final item in raw) {
    final map = item is Map<String, dynamic>
        ? item
        : item is Map<Object?, Object?>
        ? Map<String, dynamic>.from(item)
        : null;
    if (map == null) continue;
    final d = map['distance_m'];
    final e = map['elevation_m'];
    if (d is num && e is num) {
      out.add(
        ElevationSample(distanceM: d.toDouble(), elevationM: e.toDouble()),
      );
    }
  }
  return out;
}
