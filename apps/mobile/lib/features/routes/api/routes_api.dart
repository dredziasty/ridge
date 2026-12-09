import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../model/route_models.dart';

final routesApiProvider = Provider<RoutesApi>((ref) {
  return RoutesApi(ref.watch(apiClientProvider));
});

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

/// API client for saved/shared route summaries and photo counts.
class RoutesApi {
  const RoutesApi(this._client);

  final RidgeApiClient _client;

  Future<List<RouteSummary>> fetchRoutes() async {
    final rawList = await _client.getJsonList('/routes');
    final items = <RouteSummary>[];
    for (final entry in rawList) {
      if (entry is Map<String, dynamic>) {
        items.add(RouteSummaryDto.fromJson(entry).toDomain());
      } else if (entry is Map<Object?, Object?>) {
        items.add(
          RouteSummaryDto.fromJson(Map<String, dynamic>.from(entry)).toDomain(),
        );
      }
    }
    return items;
  }

  Future<Map<String, int>> fetchPhotoCounts() async {
    final rawList = await _client.getJsonList('/routes/photo-counts');
    final counts = <String, int>{};
    for (final entry in rawList) {
      final Map<String, dynamic>? map = entry is Map<String, dynamic>
          ? entry
          : entry is Map<Object?, Object?>
          ? Map<String, dynamic>.from(entry)
          : null;
      if (map == null) continue;
      final dto = RoutePhotoCountDto.fromJson(map);
      counts[dto.routeId] = dto.count;
    }
    return counts;
  }
}
