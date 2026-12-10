import 'package:flutter/foundation.dart';

/// Filter scope for `GET /routes/stats`.
enum StatsScope {
  all('all', 'Wszystkie'),
  mine('mine', 'Moje'),
  shared('shared', 'Udostępnione');

  const StatsScope(this.wireValue, this.polishLabel);

  final String wireValue;
  final String polishLabel;
}

StatsScope parseStatsScope(String? raw) {
  return switch (raw) {
    'mine' => StatsScope.mine,
    'shared' => StatsScope.shared,
    _ => StatsScope.all,
  };
}

/// Time bucket granularity returned by `GET /routes/stats`.
enum TimelineGranularity { year, month }

TimelineGranularity parseTimelineGranularity(String? raw) {
  return raw == 'month' ? TimelineGranularity.month : TimelineGranularity.year;
}

/// Metric selectable on the activity bar chart and tag ranking.
enum StatsMetric {
  distance('Dystans'),
  ascent('Podejście'),
  trips('Wycieczki');

  const StatsMetric(this.polishLabel);

  final String polishLabel;
}

@immutable
class StatsTotals {
  const StatsTotals({
    required this.tripCount,
    required this.ownedCount,
    required this.sharedCount,
    required this.totalDistanceKm,
    required this.avgDistanceKm,
    required this.totalAscentM,
    required this.avgAscentM,
    required this.totalDescentM,
    required this.totalGotPoints,
    required this.totalEstimatedMinutes,
  });

  final int tripCount;
  final int ownedCount;
  final int sharedCount;
  final double totalDistanceKm;
  final double avgDistanceKm;
  final double totalAscentM;
  final double? avgAscentM;
  final double totalDescentM;
  final int totalGotPoints;
  final int totalEstimatedMinutes;
}

@immutable
class TimelineBucket {
  const TimelineBucket({
    required this.key,
    required this.label,
    required this.tripCount,
    required this.distanceKm,
    required this.ascentM,
  });

  final String key;
  final String label;
  final int tripCount;
  final double distanceKm;
  final double ascentM;

  double valueFor(StatsMetric metric) {
    return switch (metric) {
      StatsMetric.distance => distanceKm,
      StatsMetric.ascent => ascentM,
      StatsMetric.trips => tripCount.toDouble(),
    };
  }
}

@immutable
class RouteRecord {
  const RouteRecord({
    required this.routeId,
    required this.routeName,
    this.tripDate,
    required this.value,
  });

  final String routeId;
  final String routeName;
  final String? tripDate;
  final double value;
}

@immutable
class RouteRecords {
  const RouteRecords({
    this.longestDistance,
    this.biggestAscent,
    this.highestElevation,
    this.steepestClimb,
  });

  final RouteRecord? longestDistance;
  final RouteRecord? biggestAscent;
  final RouteRecord? highestElevation;
  final RouteRecord? steepestClimb;
}

@immutable
class TagStat {
  const TagStat({
    required this.tag,
    required this.tripCount,
    required this.distanceKm,
    required this.ascentM,
  });

  final String tag;
  final int tripCount;
  final double distanceKm;
  final double ascentM;

  double valueFor(StatsMetric metric) {
    return switch (metric) {
      StatsMetric.distance => distanceKm,
      StatsMetric.ascent => ascentM,
      StatsMetric.trips => tripCount.toDouble(),
    };
  }
}

@immutable
class RouteStats {
  const RouteStats({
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

  final StatsScope scope;
  final int? year;
  final bool hasSharedRoutes;
  final List<int> availableYears;
  final int undatedCount;
  final StatsTotals totals;
  final TimelineGranularity timelineGranularity;
  final List<TimelineBucket> timeline;
  final RouteRecords records;
  final List<TagStat> tags;
}

/// Formats an integer with Polish thin-space thousands grouping (`16 420`).
String formatStatsInteger(num value) {
  final rounded = value.isFinite ? value.round() : 0;
  final neg = rounded < 0;
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    if (i > 0 && posFromRight % 3 == 0) buf.write('\u00A0');
    buf.write(digits[i]);
  }
  return neg ? '-$buf' : buf.toString();
}

/// Formats kilometers with one decimal place (`12.4 km`, `1 240.5 km`).
String formatStatsKm(double km, {bool compact = false}) {
  final safe = km.isFinite && km > 0 ? km : 0.0;
  if (compact && safe >= 100) {
    return '${formatStatsInteger(safe)} km';
  }
  final fixed = safe.toStringAsFixed(1);
  final dot = fixed.indexOf('.');
  final intPart = int.parse(fixed.substring(0, dot));
  final fracPart = fixed.substring(dot);
  return '${formatStatsInteger(intPart)}$fracPart km';
}

String formatStatsMeters(num meters) {
  final safe = meters.isFinite && meters > 0 ? meters.round() : 0;
  return '${formatStatsInteger(safe)} m';
}

String formatStatsSignedAscent(num meters) => '+${formatStatsMeters(meters)}';

String formatStatsSignedDescent(num meters) => '-${formatStatsMeters(meters)}';

/// Matches `apps/web/src/features/dashboard/model/dashboardFormat.ts#formatEffortDuration`.
String formatStatsDuration(int totalMinutes) {
  final rounded = totalMinutes < 0 ? 0 : totalMinutes;
  if (rounded == 0) return '0 h';
  final hours = rounded ~/ 60;
  final mins = rounded % 60;
  if (hours == 0) return '$mins min';
  if (mins == 0 || hours >= 100) return '${formatStatsInteger(hours)} h';
  return '${formatStatsInteger(hours)} h $mins min';
}

/// Polish pluralization for trip count (`1 wycieczka`, `2 wycieczki`, `5 wycieczek`).
String formatStatsTripsCount(int count) {
  final safe = count < 0 ? 0 : count;
  final mod10 = safe % 10;
  final mod100 = safe % 100;
  if (safe == 1) return '1 wycieczka';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return '${formatStatsInteger(safe)} wycieczki';
  }
  return '${formatStatsInteger(safe)} wycieczek';
}

String? formatStatsDate(String? isoDate) {
  if (isoDate == null || isoDate.trim().isEmpty) return null;
  final parts = isoDate.trim().split('-');
  if (parts.length != 3) return isoDate;
  return '${parts[2]}.${parts[1]}.${parts[0]}';
}

/// Sorts tags by the selected metric with deterministic tie-breakers matching `apps/web`.
List<TagStat> sortTagStats(List<TagStat> tags, StatsMetric metric) {
  final copy = List<TagStat>.of(tags);
  copy.sort((a, b) {
    final primary = switch (metric) {
      StatsMetric.ascent => b.ascentM.compareTo(a.ascentM),
      StatsMetric.trips => b.tripCount.compareTo(a.tripCount),
      StatsMetric.distance => b.distanceKm.compareTo(a.distanceKm),
    };
    if (primary != 0) return primary;
    final secondary = metric == StatsMetric.distance
        ? b.tripCount.compareTo(a.tripCount)
        : b.distanceKm.compareTo(a.distanceKm);
    if (secondary != 0) return secondary;
    return a.tag.toLowerCase().compareTo(b.tag.toLowerCase());
  });
  return copy;
}
