import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../api/routing_api.dart';

const Object _plannerSentinel = Object();
const String offlinePlanningGuardMessage =
    'Planowanie trasy wymaga połączenia z internetem.';

/// Immutable state owned by `RoutePlannerController`.
@immutable
class RoutePlannerState {
  const RoutePlannerState({
    this.isActive = false,
    this.waypoints = const <GeoCoord>[],
    this.routeCoords = const <GeoCoord>[],
    this.distanceKm = 0.0,
    this.elevationProfile,
    this.elevationStats,
    this.isRouting = false,
    this.isSaving = false,
    this.isOfflineBlocked = false,
    this.errorMessage,
  });

  final bool isActive;
  final List<GeoCoord> waypoints;
  final List<GeoCoord> routeCoords;
  final double distanceKm;
  final List<ElevationSample>? elevationProfile;
  final ElevationStats? elevationStats;
  final bool isRouting;
  final bool isSaving;
  final bool isOfflineBlocked;
  final String? errorMessage;

  bool get canUndo => waypoints.isNotEmpty && !isSaving;
  bool get canReverse => waypoints.length >= 2 && !isRouting && !isSaving;
  bool get canClear => waypoints.isNotEmpty && !isSaving;
  bool get canSave => routeCoords.length >= 2 && !isRouting && !isSaving;

  RoutePlannerState copyWith({
    bool? isActive,
    List<GeoCoord>? waypoints,
    List<GeoCoord>? routeCoords,
    double? distanceKm,
    Object? elevationProfile = _plannerSentinel,
    Object? elevationStats = _plannerSentinel,
    bool? isRouting,
    bool? isSaving,
    bool? isOfflineBlocked,
    Object? errorMessage = _plannerSentinel,
  }) {
    return RoutePlannerState(
      isActive: isActive ?? this.isActive,
      waypoints: waypoints ?? this.waypoints,
      routeCoords: routeCoords ?? this.routeCoords,
      distanceKm: distanceKm ?? this.distanceKm,
      elevationProfile: identical(elevationProfile, _plannerSentinel)
          ? this.elevationProfile
          : elevationProfile as List<ElevationSample>?,
      elevationStats: identical(elevationStats, _plannerSentinel)
          ? this.elevationStats
          : elevationStats as ElevationStats?,
      isRouting: isRouting ?? this.isRouting,
      isSaving: isSaving ?? this.isSaving,
      isOfflineBlocked: isOfflineBlocked ?? this.isOfflineBlocked,
      errorMessage: identical(errorMessage, _plannerSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

/// Stitches ordered routed legs into a single coordinate list, distance sum, and profile.
({List<GeoCoord> coords, double distanceKm, List<ElevationSample>? profile})
stitchRouteSegments(List<RouteSegment> segments) {
  final coords = <GeoCoord>[];
  var distanceKm = 0.0;
  List<ElevationSample>? profile = <ElevationSample>[];

  for (final seg in segments) {
    final startIdx = coords.isEmpty ? 0 : 1;
    for (var i = startIdx; i < seg.coords.length; i++) {
      coords.add(seg.coords[i]);
    }
    distanceKm += seg.distanceKm;

    if (profile != null) {
      if (seg.elevationProfile == null) {
        profile = null;
      } else {
        final offset = profile.isNotEmpty ? profile.last.distanceM : 0.0;
        final firstSample = profile.isEmpty ? 0 : 1;
        for (var i = firstSample; i < seg.elevationProfile!.length; i++) {
          final s = seg.elevationProfile![i];
          profile.add(
            ElevationSample(
              distanceM: offset + s.distanceM,
              elevationM: s.elevationM,
            ),
          );
        }
      }
    }
  }

  return (
    coords: coords,
    distanceKm: distanceKm,
    profile: (profile != null && profile.isNotEmpty) ? profile : null,
  );
}
