import 'package:flutter/foundation.dart';

/// Access level a user has on a saved route.
enum RouteAccessRole { owner, editor, viewer }

/// Filter chips displayed on the `"Trasy"` list screen.
enum RouteFilterChip {
  all('Wszystkie'),
  offline('Offline'),
  mine('Moje'),
  shared('Udostępnione');

  const RouteFilterChip(this.polishLabel);

  final String polishLabel;
}

/// Immutable route summary domain model mapped from `GET /routes` or Drift SQLite.
@immutable
class RouteSummary {
  const RouteSummary({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.createdAt,
    this.ascentM,
    this.tags = const <String>[],
    this.plannedForPrint = false,
    this.excludeFromStats = false,
    this.printCount = 0,
    this.thumbnailPath,
    this.tripDate,
    this.accessRole = RouteAccessRole.owner,
    this.ownerUsername = '',
    this.ownerDisplayName = '',
    this.sharedWithCount = 0,
    this.photoCount = 0,
    this.isOfflineReady = false,
    this.offlinePackSizeBytes,
  });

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
  final RouteAccessRole accessRole;
  final String ownerUsername;
  final String ownerDisplayName;
  final int sharedWithCount;
  final int photoCount;
  final bool isOfflineReady;
  final int? offlinePackSizeBytes;

  bool get isMine => accessRole == RouteAccessRole.owner;

  bool get isShared =>
      accessRole != RouteAccessRole.owner || sharedWithCount > 0;

  String get effectiveOwnerLabel =>
      ownerDisplayName.trim().isNotEmpty ? ownerDisplayName : ownerUsername;

  String get formattedDistance => formatDistanceKm(distanceKm);

  String? get formattedAscent =>
      ascentM != null ? formatAscentM(ascentM!) : null;

  String? get formattedTripDate =>
      tripDate != null ? formatTripDatePolish(tripDate!) : null;

  bool matchesFilter(RouteFilterChip filter) {
    return switch (filter) {
      RouteFilterChip.all => true,
      RouteFilterChip.offline => isOfflineReady,
      RouteFilterChip.mine => isMine,
      RouteFilterChip.shared => isShared,
    };
  }

  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (name.toLowerCase().contains(q)) return true;
    if (effectiveOwnerLabel.toLowerCase().contains(q)) return true;
    return tags.any((t) => t.toLowerCase().contains(q));
  }

  RouteSummary copyWith({
    int? photoCount,
    bool? isOfflineReady,
    int? offlinePackSizeBytes,
    bool clearOfflinePackSize = false,
  }) {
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
      accessRole: accessRole,
      ownerUsername: ownerUsername,
      ownerDisplayName: ownerDisplayName,
      sharedWithCount: sharedWithCount,
      photoCount: photoCount ?? this.photoCount,
      isOfflineReady: isOfflineReady ?? this.isOfflineReady,
      offlinePackSizeBytes: clearOfflinePackSize
          ? null
          : (offlinePackSizeBytes ?? this.offlinePackSizeBytes),
    );
  }
}

RouteAccessRole parseRouteAccessRole(String? raw) {
  return switch (raw) {
    'editor' => RouteAccessRole.editor,
    'viewer' => RouteAccessRole.viewer,
    _ => RouteAccessRole.owner,
  };
}

String serializeRouteAccessRole(RouteAccessRole role) {
  return switch (role) {
    RouteAccessRole.owner => 'owner',
    RouteAccessRole.editor => 'editor',
    RouteAccessRole.viewer => 'viewer',
  };
}

String formatDistanceKm(double km) => '${km.toStringAsFixed(2)} km';

String formatAscentM(double ascentM) => '${ascentM.round()} m';

/// Formats `YYYY-MM-DD` (or ISO date prefix) as `DD.MM.YYYY` matching `apps/web`.
String formatTripDatePolish(String raw) {
  final trimmed = raw.trim();
  if (trimmed.length >= 10) {
    final parts = trimmed.substring(0, 10).split('-');
    if (parts.length == 3 &&
        parts[0].length == 4 &&
        parts[1].length == 2 &&
        parts[2].length == 2) {
      return '${parts[2]}.${parts[1]}.${parts[0]}';
    }
  }
  return trimmed;
}
