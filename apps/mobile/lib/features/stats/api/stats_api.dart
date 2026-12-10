import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../model/stats_models.dart';

final statsApiProvider = Provider<StatsApi>((ref) {
  return StatsApi(ref.watch(apiClientProvider));
});

/// Explicit wire DTO matching `apps/server/src/routes/stats_dto.rs#RouteStatsResponseDto`.
class RouteStatsResponseDto {
  const RouteStatsResponseDto({
    required this.rawJson,
    required this.scope,
    required this.year,
    required this.hasSharedRoutes,
    required this.availableYears,
    required this.undatedCount,
    required this.totals,
    required this.timelineGranularity,
    required this.timeline,
    required this.records,
    required this.tags,
  });

  factory RouteStatsResponseDto.fromJson(Map<String, dynamic> json) {
    final totalsMap = _asMap(json['totals']);
    final recordsMap = _asMap(json['records']);
    if (totalsMap == null || recordsMap == null) {
      throw const InvalidResponseApiError(
        message: 'Invalid route stats payload',
      );
    }

    final rawYears = json['available_years'];
    final availableYears = <int>[
      if (rawYears is List<dynamic>)
        for (final y in rawYears)
          if (y is num) y.toInt(),
    ];

    final rawTimeline = json['timeline'];
    final timeline = <TimelineBucket>[];
    if (rawTimeline is List<dynamic>) {
      for (final item in rawTimeline) {
        final m = _asMap(item);
        if (m == null) continue;
        timeline.add(
          TimelineBucket(
            key: m['key'] as String? ?? '',
            label: m['label'] as String? ?? '',
            tripCount: (m['trip_count'] as num?)?.toInt() ?? 0,
            distanceKm: (m['distance_km'] as num?)?.toDouble() ?? 0.0,
            ascentM: (m['ascent_m'] as num?)?.toDouble() ?? 0.0,
          ),
        );
      }
    }

    final rawTags = json['tags'];
    final tags = <TagStat>[];
    if (rawTags is List<dynamic>) {
      for (final item in rawTags) {
        final m = _asMap(item);
        if (m == null) continue;
        tags.add(
          TagStat(
            tag: m['tag'] as String? ?? '',
            tripCount: (m['trip_count'] as num?)?.toInt() ?? 0,
            distanceKm: (m['distance_km'] as num?)?.toDouble() ?? 0.0,
            ascentM: (m['ascent_m'] as num?)?.toDouble() ?? 0.0,
          ),
        );
      }
    }

    return RouteStatsResponseDto(
      rawJson: json,
      scope: json['scope'] as String? ?? 'all',
      year: (json['year'] as num?)?.toInt(),
      hasSharedRoutes: json['has_shared_routes'] as bool? ?? false,
      availableYears: availableYears,
      undatedCount: (json['undated_count'] as num?)?.toInt() ?? 0,
      totals: StatsTotals(
        tripCount: (totalsMap['trip_count'] as num?)?.toInt() ?? 0,
        ownedCount: (totalsMap['owned_count'] as num?)?.toInt() ?? 0,
        sharedCount: (totalsMap['shared_count'] as num?)?.toInt() ?? 0,
        totalDistanceKm:
            (totalsMap['total_distance_km'] as num?)?.toDouble() ?? 0.0,
        avgDistanceKm:
            (totalsMap['avg_distance_km'] as num?)?.toDouble() ?? 0.0,
        totalAscentM: (totalsMap['total_ascent_m'] as num?)?.toDouble() ?? 0.0,
        avgAscentM: (totalsMap['avg_ascent_m'] as num?)?.toDouble(),
        totalDescentM:
            (totalsMap['total_descent_m'] as num?)?.toDouble() ?? 0.0,
        totalGotPoints: (totalsMap['total_got_points'] as num?)?.toInt() ?? 0,
        totalEstimatedMinutes:
            (totalsMap['total_estimated_minutes'] as num?)?.toInt() ?? 0,
      ),
      timelineGranularity: json['timeline_granularity'] as String? ?? 'year',
      timeline: timeline,
      records: RouteRecords(
        longestDistance: _parseRecord(recordsMap['longest_distance']),
        biggestAscent: _parseRecord(recordsMap['biggest_ascent']),
        highestElevation: _parseRecord(recordsMap['highest_elevation']),
        steepestClimb: _parseRecord(recordsMap['steepest_climb']),
      ),
      tags: tags,
    );
  }

  final Map<String, dynamic> rawJson;
  final String scope;
  final int? year;
  final bool hasSharedRoutes;
  final List<int> availableYears;
  final int undatedCount;
  final StatsTotals totals;
  final String timelineGranularity;
  final List<TimelineBucket> timeline;
  final RouteRecords records;
  final List<TagStat> tags;

  RouteStats toDomain() => RouteStats(
    scope: parseStatsScope(scope),
    year: year,
    hasSharedRoutes: hasSharedRoutes,
    availableYears: availableYears,
    undatedCount: undatedCount,
    totals: totals,
    timelineGranularity: parseTimelineGranularity(timelineGranularity),
    timeline: timeline,
    records: records,
    tags: tags,
  );

  String encodeForCache() => jsonEncode(rawJson);

  static RouteRecord? _parseRecord(Object? raw) {
    final m = _asMap(raw);
    if (m == null) return null;
    final id = m['route_id'];
    final name = m['route_name'];
    final val = m['value'];
    if (id is! String || name is! String || val is! num) return null;
    return RouteRecord(
      routeId: id,
      routeName: name,
      tripDate: m['trip_date'] as String?,
      value: val.toDouble(),
    );
  }

  static Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map<Object?, Object?>) return Map<String, dynamic>.from(raw);
    return null;
  }
}

/// Decodes a cached JSON snapshot stored in Drift `cached_stats_snapshots`.
RouteStats? tryDecodeRouteStatsCache(String rawJson) {
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return null;
    return RouteStatsResponseDto.fromJson(decoded).toDomain();
  } catch (_) {
    return null;
  }
}

/// API client for `GET /routes/stats?scope=<all|mine|shared>&year=<optional>`.
class StatsApi {
  const StatsApi(this._client);

  final RidgeApiClient _client;

  Future<({RouteStats stats, String rawJson})> fetchStats({
    required StatsScope scope,
    int? year,
  }) async {
    final json = await _client.getJson(
      '/routes/stats',
      queryParameters: <String, Object?>{
        'scope': scope.wireValue,
        'year': ?year,
      },
    );
    final dto = RouteStatsResponseDto.fromJson(json);
    return (stats: dto.toDomain(), rawJson: dto.encodeForCache());
  }
}
