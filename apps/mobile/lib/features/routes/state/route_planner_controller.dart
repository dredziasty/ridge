import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/platform/connectivity_adapter.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../api/routes_api.dart';
import '../api/routing_api.dart';
import '../model/route_models.dart';
import 'route_planner_state.dart';
import 'routes_list_controller.dart';

export 'route_planner_state.dart';

final routePlannerControllerProvider =
    NotifierProvider<RoutePlannerController, RoutePlannerState>(
      RoutePlannerController.new,
    );

/// Manages online trail-snapped route planning (`POST /route`), waypoint undo/reverse,
/// live elevation/GOT aggregation, offline guard, and `POST /routes` (`source: "routed"`).
class RoutePlannerController extends Notifier<RoutePlannerState> {
  final Map<String, RouteSegment> _segmentCache = <String, RouteSegment>{};
  CancelToken? _activeCancel;
  int _routingEpoch = 0;

  @override
  RoutePlannerState build() {
    ref.onDispose(() {
      _activeCancel?.cancel('disposed');
      _activeCancel = null;
    });
    return const RoutePlannerState();
  }

  Future<void> enterPlanning() async {
    final offline = await _isOffline();
    if (!ref.mounted) return;
    state = state.copyWith(
      isActive: true,
      isOfflineBlocked: offline,
      errorMessage: offline ? offlinePlanningGuardMessage : null,
    );
  }

  void exitPlanning() {
    _cancelInFlight();
    state = const RoutePlannerState();
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(errorMessage: null);
  }

  Future<void> addWaypoint(GeoCoord coord) async {
    if (!state.isActive || state.isSaving) return;
    if (await _isOffline()) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isOfflineBlocked: true,
        errorMessage: offlinePlanningGuardMessage,
      );
      return;
    }
    if (!ref.mounted) return;
    final nextWaypoints = <GeoCoord>[...state.waypoints, coord];
    state = state.copyWith(
      waypoints: nextWaypoints,
      isOfflineBlocked: false,
      errorMessage: null,
    );
    await _recomputeCombinedRoute(nextWaypoints);
  }

  Future<void> undoLastWaypoint() async {
    if (!state.canUndo) return;
    final nextWaypoints = state.waypoints.sublist(
      0,
      state.waypoints.length - 1,
    );
    state = state.copyWith(waypoints: nextWaypoints, errorMessage: null);
    await _recomputeCombinedRoute(nextWaypoints);
  }

  Future<void> reverseRoute() async {
    if (!state.canReverse) return;
    if (await _isOffline()) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isOfflineBlocked: true,
        errorMessage: offlinePlanningGuardMessage,
      );
      return;
    }
    if (!ref.mounted) return;
    final reversed = state.waypoints.reversed.toList(growable: false);
    state = state.copyWith(
      waypoints: reversed,
      isOfflineBlocked: false,
      errorMessage: null,
    );
    await _recomputeCombinedRoute(reversed);
  }

  void clearRoute() {
    _cancelInFlight();
    state = state.copyWith(
      waypoints: const <GeoCoord>[],
      routeCoords: const <GeoCoord>[],
      distanceKm: 0.0,
      elevationProfile: null,
      elevationStats: null,
      isRouting: false,
      errorMessage: state.isOfflineBlocked ? offlinePlanningGuardMessage : null,
    );
  }

  Future<RouteSummary> savePlannedRoute({
    required String name,
    List<String> tags = const <String>[],
    String? tripDate,
    bool excludeFromStats = false,
  }) async {
    if (!state.canSave) {
      throw const ClientApiError(
        statusCode: 400,
        message: 'Dodaj co najmniej dwa punkty na mapie.',
      );
    }
    state = state.copyWith(isSaving: true, errorMessage: null);
    try {
      final api = ref.read(routesApiProvider);
      final request = CreateRouteRequestDto(
        name: name.trim(),
        distanceKm: state.distanceKm,
        waypoints: state.waypoints,
        routeCoords: state.routeCoords,
        elevationProfile: null,
        source: 'routed',
        tags: tags,
        tripDate: tripDate,
      );
      var created = await api.createRoute(request);
      if (excludeFromStats) {
        try {
          created = await api.setRouteStatsExclusion(
            created.id,
            excludeFromStats: true,
          );
        } catch (_) {}
      }
      await ref
          .read(routesDaoProvider)
          .upsertRouteSummary(routeSummaryToCompanion(created, 0));
      if (ref.mounted) {
        ref
            .read(routesListControllerProvider.notifier)
            .upsertRouteInList(created);
        state = const RoutePlannerState();
      }
      return created;
    } finally {
      if (ref.mounted && state.isSaving) {
        state = state.copyWith(isSaving: false);
      }
    }
  }

  Future<void> _recomputeCombinedRoute(List<GeoCoord> waypoints) async {
    _cancelInFlight();
    final epoch = ++_routingEpoch;

    if (waypoints.length < 2) {
      state = state.copyWith(
        routeCoords: const <GeoCoord>[],
        distanceKm: 0.0,
        elevationProfile: null,
        elevationStats: null,
        isRouting: false,
      );
      return;
    }

    final token = CancelToken();
    _activeCancel = token;
    state = state.copyWith(isRouting: true, errorMessage: null);

    try {
      final segments = await Future.wait([
        for (var i = 0; i < waypoints.length - 1; i++)
          _getSegmentCached(waypoints[i], waypoints[i + 1], token),
      ]);
      if (!ref.mounted || epoch != _routingEpoch || token.isCancelled) return;

      final combined = stitchRouteSegments(segments);
      state = state.copyWith(
        routeCoords: combined.coords,
        distanceKm: combined.distanceKm,
        elevationProfile: combined.profile,
        elevationStats: computeElevationStats(combined.profile),
        isRouting: false,
        isOfflineBlocked: false,
        errorMessage: null,
      );
    } on DioException catch (err) {
      if (CancelToken.isCancel(err)) return;
      if (!ref.mounted || epoch != _routingEpoch) return;
      state = state.copyWith(
        isRouting: false,
        errorMessage: mapDioException(err).userMessage,
      );
    } on NetworkApiError {
      if (!ref.mounted || epoch != _routingEpoch) return;
      state = state.copyWith(
        isRouting: false,
        isOfflineBlocked: true,
        errorMessage: offlinePlanningGuardMessage,
      );
    } on ApiError catch (err) {
      if (!ref.mounted || epoch != _routingEpoch) return;
      state = state.copyWith(isRouting: false, errorMessage: err.userMessage);
    } catch (_) {
      if (!ref.mounted || epoch != _routingEpoch) return;
      state = state.copyWith(
        isRouting: false,
        errorMessage: 'Nie udało się wyznaczyć odcinka trasy.',
      );
    }
  }

  Future<RouteSegment> _getSegmentCached(
    GeoCoord a,
    GeoCoord b,
    CancelToken token,
  ) async {
    final key =
        '${a.lon.toStringAsFixed(6)},${a.lat.toStringAsFixed(6)}->'
        '${b.lon.toStringAsFixed(6)},${b.lat.toStringAsFixed(6)}';
    final cached = _segmentCache[key];
    if (cached != null) return cached;

    final fetched = await ref
        .read(routingApiProvider)
        .fetchSegment(from: a, to: b, cancelToken: token);
    if (_segmentCache.length >= 128) {
      _segmentCache.remove(_segmentCache.keys.first);
    }
    _segmentCache[key] = fetched;
    return fetched;
  }

  Future<bool> _isOffline() async {
    final auth = ref.read(authControllerProvider);
    if (auth.connectionMode == ConnectionMode.offlineCached) return true;
    final transport = await ref
        .read(connectivityAdapterProvider)
        .currentTransport();
    return transport == NetworkTransport.offline;
  }

  void _cancelInFlight() {
    _activeCancel?.cancel('superseded');
    _activeCancel = null;
  }
}
