import 'package:flutter/foundation.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../map/model/map_models.dart';
import '../model/route_detail_models.dart';

const Object _detailSentinel = Object();

/// Immutable state owned by `RouteDetailController`.
@immutable
class RouteDetailState {
  const RouteDetailState({
    required this.routeId,
    this.route,
    this.places = const <RouteProfilePlace>[],
    this.elevationStats,
    this.cumulativeDistancesM = const <double>[],
    this.scrubDistanceM,
    this.activePoiId,
    this.isInitialLoading = true,
    this.isRefreshing = false,
    this.isShowingOfflineCache = false,
    this.isMutating = false,
    this.isDeleted = false,
    this.errorMessage,
  });

  final String routeId;
  final SavedRoute? route;
  final List<RouteProfilePlace> places;
  final ElevationStats? elevationStats;
  final List<double> cumulativeDistancesM;
  final double? scrubDistanceM;
  final String? activePoiId;
  final bool isInitialLoading;
  final bool isRefreshing;
  final bool isShowingOfflineCache;
  final bool isMutating;
  final bool isDeleted;
  final String? errorMessage;

  double get totalCoordsDistanceM =>
      cumulativeDistancesM.isNotEmpty ? cumulativeDistancesM.last : 0.0;

  RouteHoverPoint? get scrubPoint {
    final activeRoute = route;
    final dist = scrubDistanceM;
    if (activeRoute == null ||
        dist == null ||
        activeRoute.elevationProfile == null) {
      return null;
    }
    return sampleRoutePointAtDistance(
      activeRoute.routeCoords,
      cumulativeDistancesM,
      activeRoute.elevationProfile!,
      dist,
    );
  }

  RouteDetailState copyWith({
    Object? route = _detailSentinel,
    List<RouteProfilePlace>? places,
    Object? elevationStats = _detailSentinel,
    List<double>? cumulativeDistancesM,
    Object? scrubDistanceM = _detailSentinel,
    Object? activePoiId = _detailSentinel,
    bool? isInitialLoading,
    bool? isRefreshing,
    bool? isShowingOfflineCache,
    bool? isMutating,
    bool? isDeleted,
    Object? errorMessage = _detailSentinel,
  }) {
    return RouteDetailState(
      routeId: routeId,
      route: identical(route, _detailSentinel)
          ? this.route
          : route as SavedRoute?,
      places: places ?? this.places,
      elevationStats: identical(elevationStats, _detailSentinel)
          ? this.elevationStats
          : elevationStats as ElevationStats?,
      cumulativeDistancesM: cumulativeDistancesM ?? this.cumulativeDistancesM,
      scrubDistanceM: identical(scrubDistanceM, _detailSentinel)
          ? this.scrubDistanceM
          : scrubDistanceM as double?,
      activePoiId: identical(activePoiId, _detailSentinel)
          ? this.activePoiId
          : activePoiId as String?,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isShowingOfflineCache:
          isShowingOfflineCache ?? this.isShowingOfflineCache,
      isMutating: isMutating ?? this.isMutating,
      isDeleted: isDeleted ?? this.isDeleted,
      errorMessage: identical(errorMessage, _detailSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

/// Share dialog data bundle returned by `RouteDetailController.loadShareData`.
@immutable
class RouteShareDialogData {
  const RouteShareDialogData({required this.peers, required this.shares});

  final List<PeerUser> peers;
  final List<RouteShare> shares;
}
