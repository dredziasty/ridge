import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../map/api/places_api.dart';
import '../../map/model/map_models.dart';
import '../api/routes_api.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';
import 'route_cache_mapper.dart';
import 'route_detail_state.dart';
import 'routes_list_controller.dart';

export 'route_detail_state.dart';

final routeDetailControllerProvider = NotifierProvider.autoDispose
    .family<RouteDetailController, RouteDetailState, String>(
      RouteDetailController.new,
    );

/// Offline-first controller for a single saved/shared route detail screen.
class RouteDetailController extends Notifier<RouteDetailState> {
  RouteDetailController(this.routeId);

  final String routeId;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  bool _initialized = false;

  @override
  RouteDetailState build() {
    ref.onDispose(() {
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
    });

    if (!_initialized) {
      _initialized = true;
      _realtimeSub = ref.read(realtimeClientProvider).events.listen((event) {
        if (event is RealtimeRouteChangedEvent && event.routeId == routeId) {
          unawaited(refresh(silent: true));
        } else if (event is RealtimeResyncEvent) {
          unawaited(refresh(silent: true));
        } else if (event is RealtimeRouteRemovedEvent &&
            event.routeId == routeId) {
          state = state.copyWith(isDeleted: true);
        }
      });
      unawaited(Future.microtask(loadInitial));
    }

    return RouteDetailState(routeId: routeId);
  }

  /// Hydrates route & along-route POIs from Drift SQLite first, then refreshes online.
  Future<void> loadInitial() async {
    final dao = ref.read(routesDaoProvider);
    try {
      final cachedRow = await dao.getRouteById(routeId);
      final cachedPlaceRows = await dao.listRoutePlaces(routeId);
      if (!ref.mounted) return;
      if (cachedRow != null) {
        final saved = savedRouteFromRow(cachedRow);
        final places = cachedPlaceRows
            .map(routePlaceFromRow)
            .toList(growable: false);
        _applyRoute(
          saved,
          places: places,
          isInitialLoading: false,
          isShowingOfflineCache:
              ref.read(authControllerProvider).connectionMode ==
              ConnectionMode.offlineCached,
        );
      }
    } catch (_) {}

    if (!ref.mounted) return;
    await refresh(silent: state.route != null);
  }

  /// Refreshes full route detail (`GET /routes/{id}`) and along-route POIs when online.
  Future<void> refresh({bool silent = false}) async {
    if (state.isRefreshing) return;
    state = state.copyWith(
      isRefreshing: true,
      errorMessage: silent ? state.errorMessage : null,
    );

    final api = ref.read(routesApiProvider);
    final placesApi = ref.read(placesApiProvider);
    final dao = ref.read(routesDaoProvider);

    try {
      final fetched = await api.fetchRouteDetail(routeId);
      if (!ref.mounted) return;

      final existingPhotoCount = state.route?.summary.photoCount ?? 0;
      final existingOffline = state.route?.summary.isOfflineReady ?? false;
      final mergedRoute = fetched.copyWith(
        summary: fetched.summary.copyWith(
          photoCount: existingPhotoCount,
          isOfflineReady: existingOffline,
        ),
      );

      await dao.upsertRouteDetail(savedRouteToDetailCompanion(mergedRoute));
      if (!ref.mounted) return;

      var places = state.places;
      if (mergedRoute.routeCoords.length >= 2) {
        try {
          final fetchedPlaces = await placesApi.fetchPlacesAlongRoute(
            mergedRoute.routeCoords,
          );
          if (!ref.mounted) return;
          places = fetchedPlaces;
          await dao.replaceRoutePlaces(
            routeId,
            places
                .map((p) => routePlaceToCompanion(routeId, p))
                .toList(growable: false),
          );
        } catch (_) {
          // Keep cached POIs if the optional along-route lookup fails.
        }
      }

      if (!ref.mounted) return;
      _applyRoute(
        mergedRoute,
        places: places,
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: false,
        errorMessage: null,
      );
      ref
          .read(routesListControllerProvider.notifier)
          .upsertRouteInList(mergedRoute.summary);
    } on ApiError catch (err) {
      if (!ref.mounted) return;
      final hasCached = state.route != null;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasCached,
        errorMessage: hasCached ? null : err.userMessage,
      );
    } catch (_) {
      if (!ref.mounted) return;
      final hasCached = state.route != null;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasCached,
        errorMessage: hasCached ? null : 'Nie udało się wczytać trasy.',
      );
    }
  }

  void setScrubDistance(double? distanceM, {String? poiId}) {
    state = state.copyWith(scrubDistanceM: distanceM, activePoiId: poiId);
  }

  void focusPoi(RouteProfilePlace poi) {
    final profileTotalM = state.elevationStats?.distanceM ?? 0.0;
    final coordsTotalM = state.totalCoordsDistanceM;
    final scale = (coordsTotalM > 0 && profileTotalM > 0)
        ? profileTotalM / coordsTotalM
        : 1.0;
    final targetDistM = (poi.routeDistanceM * scale).clamp(
      0.0,
      profileTotalM > 0 ? profileTotalM : poi.routeDistanceM,
    );
    state = state.copyWith(scrubDistanceM: targetDistM, activePoiId: poi.id);
  }

  Future<RouteSummary> updateMeta(UpdateRouteMetaPatch patch) async {
    state = state.copyWith(isMutating: true);
    try {
      final updated = await ref
          .read(routesApiProvider)
          .updateRouteMeta(routeId, patch);
      await _persistSummaryUpdate(updated);
      return updated;
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<RouteSummary> setExcludeFromStats(bool exclude) async {
    state = state.copyWith(isMutating: true);
    try {
      final updated = await ref
          .read(routesApiProvider)
          .setRouteStatsExclusion(routeId, excludeFromStats: exclude);
      await _persistSummaryUpdate(updated);
      return updated;
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<RouteSummary> copyRoute({String? name}) async {
    state = state.copyWith(isMutating: true);
    try {
      final copied = await ref
          .read(routesApiProvider)
          .copyRoute(routeId, name: name);
      await ref
          .read(routesDaoProvider)
          .upsertRouteSummary(routeSummaryToCompanion(copied, 0));
      if (ref.mounted) {
        ref
            .read(routesListControllerProvider.notifier)
            .upsertRouteInList(copied);
      }
      return copied;
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<void> deleteRoute() async {
    state = state.copyWith(isMutating: true);
    try {
      await ref.read(routesApiProvider).deleteRoute(routeId);
      await ref.read(routesDaoProvider).deleteRouteById(routeId);
      if (ref.mounted) {
        ref
            .read(routesListControllerProvider.notifier)
            .removeRouteFromList(routeId);
        state = state.copyWith(isDeleted: true);
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<void> leaveSharedRoute() async {
    state = state.copyWith(isMutating: true);
    try {
      await ref.read(routesApiProvider).leaveSharedRoute(routeId);
      await ref.read(routesDaoProvider).deleteRouteById(routeId);
      if (ref.mounted) {
        ref
            .read(routesListControllerProvider.notifier)
            .removeRouteFromList(routeId);
        state = state.copyWith(isDeleted: true);
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<RouteShareDialogData> loadShareData() async {
    final api = ref.read(routesApiProvider);
    final results = await Future.wait([
      api.listPeerUsers(),
      api.listRouteShares(routeId),
    ]);
    return RouteShareDialogData(
      peers: results[0] as List<PeerUser>,
      shares: results[1] as List<RouteShare>,
    );
  }

  Future<RouteShare> upsertShare({
    required String userId,
    required RouteSharePermission permission,
  }) async {
    final created = await ref
        .read(routesApiProvider)
        .upsertRouteShare(routeId, userId: userId, permission: permission);
    unawaited(refresh(silent: true));
    return created;
  }

  Future<void> removeShare(String targetUserId) async {
    await ref.read(routesApiProvider).deleteRouteShare(routeId, targetUserId);
    unawaited(refresh(silent: true));
  }

  Future<void> _persistSummaryUpdate(RouteSummary updated) async {
    final current = state.route;
    final mergedSummary = current != null
        ? updated.copyWith(
            photoCount: current.summary.photoCount,
            isOfflineReady: current.summary.isOfflineReady,
          )
        : updated;
    await ref
        .read(routesDaoProvider)
        .upsertRouteSummary(
          routeSummaryToCompanion(mergedSummary, mergedSummary.photoCount),
        );
    if (!ref.mounted) return;
    if (current != null) {
      state = state.copyWith(route: current.copyWith(summary: mergedSummary));
    }
    ref
        .read(routesListControllerProvider.notifier)
        .upsertRouteInList(mergedSummary);
  }

  void _applyRoute(
    SavedRoute saved, {
    required List<RouteProfilePlace> places,
    required bool isInitialLoading,
    bool? isRefreshing,
    required bool isShowingOfflineCache,
    Object? errorMessage,
  }) {
    final stats = computeElevationStats(saved.elevationProfile);
    final cumDist = buildCumulativeDistancesM(saved.routeCoords);
    state = state.copyWith(
      route: saved,
      places: places,
      elevationStats: stats,
      cumulativeDistancesM: cumDist,
      isInitialLoading: isInitialLoading,
      isRefreshing: isRefreshing ?? state.isRefreshing,
      isShowingOfflineCache: isShowingOfflineCache,
      errorMessage: errorMessage,
    );
  }
}
