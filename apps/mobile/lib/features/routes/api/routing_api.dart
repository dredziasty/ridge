import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';

final routingApiProvider = Provider<RoutingApi>((ref) {
  return RoutingApi(ref.watch(apiClientProvider));
});

/// Single trail-snapped routed leg returned by `POST /route`.
@immutable
class RouteSegment {
  const RouteSegment({
    required this.coords,
    required this.distanceKm,
    this.ascentM,
    this.elevationProfile,
  });

  final List<GeoCoord> coords;
  final double distanceKm;
  final double? ascentM;
  final List<ElevationSample>? elevationProfile;
}

/// Explicit wire DTO for `POST /route` (`RouteResponseDto` in `apps/server/src/routing/dto.rs`).
class RouteSegmentDto {
  const RouteSegmentDto({
    required this.coords,
    required this.distanceKm,
    required this.ascentM,
    required this.elevationProfile,
  });

  factory RouteSegmentDto.fromJson(Map<String, dynamic> json) {
    final rawCoords = json['coordinates'];
    if (rawCoords is! List<dynamic>) {
      throw const InvalidResponseApiError(
        message: 'Invalid route segment payload',
      );
    }
    final coords = <GeoCoord>[];
    for (final pair in rawCoords) {
      if (pair is List<dynamic> && pair.length >= 2) {
        final lon = pair[0];
        final lat = pair[1];
        if (lon is num && lat is num) {
          coords.add(GeoCoord(lon: lon.toDouble(), lat: lat.toDouble()));
        }
      }
    }

    final rawProfile = json['elevation_profile'];
    List<ElevationSample>? profile;
    if (rawProfile is List<dynamic>) {
      profile = <ElevationSample>[];
      for (final item in rawProfile) {
        final map = item is Map<String, dynamic>
            ? item
            : item is Map<Object?, Object?>
            ? Map<String, dynamic>.from(item)
            : null;
        if (map == null) continue;
        final d = map['distance_m'];
        final e = map['elevation_m'];
        if (d is num && e is num) {
          profile.add(
            ElevationSample(distanceM: d.toDouble(), elevationM: e.toDouble()),
          );
        }
      }
    }

    return RouteSegmentDto(
      coords: coords,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0.0,
      ascentM: (json['ascent_m'] as num?)?.toDouble(),
      elevationProfile: profile,
    );
  }

  final List<GeoCoord> coords;
  final double distanceKm;
  final double? ascentM;
  final List<ElevationSample>? elevationProfile;

  RouteSegment toDomain() => RouteSegment(
    coords: coords,
    distanceKm: distanceKm,
    ascentM: ascentM,
    elevationProfile: elevationProfile,
  );
}

/// Online trail-snapping routing client (`POST /route?lon1=...&lat1=...&lon2=...&lat2=...`).
class RoutingApi {
  const RoutingApi(this._client);

  final RidgeApiClient _client;

  Future<RouteSegment> fetchSegment({
    required GeoCoord from,
    required GeoCoord to,
    CancelToken? cancelToken,
  }) async {
    final json = await _client.postJson(
      '/route',
      queryParameters: <String, Object?>{
        'lon1': from.lon,
        'lat1': from.lat,
        'lon2': to.lon,
        'lat2': to.lat,
      },
      cancelToken: cancelToken,
    );
    return RouteSegmentDto.fromJson(json).toDomain();
  }
}
