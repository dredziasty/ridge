import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import 'route_models.dart';

/// Suggested Polish mountain tags matching `apps/web/src/features/routes/state/routeConstants.ts`.
const List<String> suggestedRouteTags = <String>[
  'Tatry',
  'Beskidy',
  'Bieszczady',
  'Sudety',
  'KGP',
  'Zima',
];

/// Share permission level on a shared route (`editor` or `viewer`).
enum RouteSharePermission {
  editor('Edycja', 'editor'),
  viewer('Podgląd', 'viewer');

  const RouteSharePermission(this.polishLabel, this.wireValue);

  final String polishLabel;
  final String wireValue;
}

RouteSharePermission parseRouteSharePermission(String? raw) {
  return raw == 'viewer'
      ? RouteSharePermission.viewer
      : RouteSharePermission.editor;
}

/// Full saved route domain model hydrated from `GET /routes/{id}` or Drift SQLite.
@immutable
class SavedRoute {
  const SavedRoute({
    required this.summary,
    this.waypoints = const <GeoCoord>[],
    this.routeCoords = const <GeoCoord>[],
    this.elevationProfile,
    this.source,
  });

  final RouteSummary summary;
  final List<GeoCoord> waypoints;
  final List<GeoCoord> routeCoords;
  final List<ElevationSample>? elevationProfile;
  final String? source;

  String get id => summary.id;
  String get name => summary.name;
  double get distanceKm => summary.distanceKm;
  RouteAccessRole get accessRole => summary.accessRole;
  bool get isOwner => summary.accessRole == RouteAccessRole.owner;
  bool get canEdit =>
      summary.accessRole == RouteAccessRole.owner ||
      summary.accessRole == RouteAccessRole.editor;
  bool get hasGeometry => routeCoords.length >= 2;
  bool get hasElevationProfile =>
      elevationProfile != null && elevationProfile!.length >= 2;

  GeoBounds? get bounds => computeGeoBounds(routeCoords);

  SavedRoute copyWith({
    RouteSummary? summary,
    List<GeoCoord>? waypoints,
    List<GeoCoord>? routeCoords,
    List<ElevationSample>? elevationProfile,
    bool clearElevationProfile = false,
    String? source,
  }) {
    return SavedRoute(
      summary: summary ?? this.summary,
      waypoints: waypoints ?? this.waypoints,
      routeCoords: routeCoords ?? this.routeCoords,
      elevationProfile: clearElevationProfile
          ? null
          : (elevationProfile ?? this.elevationProfile),
      source: source ?? this.source,
    );
  }
}

/// Metadata patch payload for `PATCH /routes/{id}` supporting tri-state `trip_date`.
@immutable
class UpdateRouteMetaPatch {
  const UpdateRouteMetaPatch({
    this.name,
    this.tags,
    this.plannedForPrint,
    this.tripDate,
    this.includeTripDate = false,
  });

  final String? name;
  final List<String>? tags;
  final bool? plannedForPrint;
  final String? tripDate;
  final bool includeTripDate;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      if (name != null) 'name': name,
      if (tags != null) 'tags': tags,
      if (plannedForPrint != null) 'planned_for_print': plannedForPrint,
      if (includeTripDate) 'trip_date': tripDate,
    };
  }
}

/// Share entry returned by `GET /routes/{id}/shares` and `POST /routes/{id}/shares`.
@immutable
class RouteShare {
  const RouteShare({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.permission,
    required this.createdAt,
  });

  final String userId;
  final String username;
  final String displayName;
  final RouteSharePermission permission;
  final String createdAt;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName : username;

  RouteShare copyWith({RouteSharePermission? permission}) {
    return RouteShare(
      userId: userId,
      username: username,
      displayName: displayName,
      permission: permission ?? this.permission,
      createdAt: createdAt,
    );
  }
}

/// Active peer user returned by `GET /users` for the route sharing picker.
@immutable
class PeerUser {
  const PeerUser({
    required this.id,
    required this.username,
    required this.displayName,
  });

  final String id;
  final String username;
  final String displayName;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName : username;
}
