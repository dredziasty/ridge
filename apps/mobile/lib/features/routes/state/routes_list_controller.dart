import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/offline_packs_dao.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../api/routes_api.dart';
import '../model/route_models.dart';
import 'route_cache_mapper.dart';

export 'route_cache_mapper.dart'
    show routeSummaryFromRow, routeSummaryToCompanion;

const Object _routesSentinel = Object();

@immutable
class RoutesListState {
  const RoutesListState({
    this.routes = const <RouteSummary>[],
    this.filter = RouteFilterChip.all,
    this.searchQuery = '',
    this.isInitialLoading = true,
    this.isRefreshing = false,
    this.isShowingOfflineCache = false,
    this.errorMessage,
  });

  final List<RouteSummary> routes;
  final RouteFilterChip filter;
  final String searchQuery;
  final bool isInitialLoading;
  final bool isRefreshing;
  final bool isShowingOfflineCache;
  final String? errorMessage;

  List<RouteSummary> get visibleRoutes => routes
      .where((r) => r.matchesFilter(filter) && r.matchesQuery(searchQuery))
      .toList(growable: false);

  int countForFilter(RouteFilterChip chip) =>
      routes.where((r) => r.matchesFilter(chip)).length;

  bool get hasActiveFilters =>
      filter != RouteFilterChip.all || searchQuery.trim().isNotEmpty;

  RoutesListState copyWith({
    List<RouteSummary>? routes,
    RouteFilterChip? filter,
    String? searchQuery,
    bool? isInitialLoading,
    bool? isRefreshing,
    bool? isShowingOfflineCache,
    Object? errorMessage = _routesSentinel,
  }) {
    return RoutesListState(
      routes: routes ?? this.routes,
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isShowingOfflineCache:
          isShowingOfflineCache ?? this.isShowingOfflineCache,
      errorMessage: identical(errorMessage, _routesSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

final routesListControllerProvider =
    NotifierProvider<RoutesListController, RoutesListState>(
      RoutesListController.new,
    );

/// Offline-first controller for `"Trasy"`: reads Drift SQLite immediately,
/// refreshes `/routes` + `/routes/photo-counts` in background, and applies live `/ws` events.
class RoutesListController extends Notifier<RoutesListState> {
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<Map<String, int>>? _offlineSizesSub;
  Map<String, int> _offlineSizes = const <String, int>{};
  Timer? _debounceRefreshTimer;
  bool _initialized = false;

  @override
  RoutesListState build() {
    ref.onDispose(() {
      _debounceRefreshTimer?.cancel();
      _debounceRefreshTimer = null;
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
      unawaited(_offlineSizesSub?.cancel());
      _offlineSizesSub = null;
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (prev?.status != AuthStatus.authenticated &&
          next.status == AuthStatus.authenticated) {
        unawaited(loadInitial());
      } else if (next.status == AuthStatus.unauthenticated) {
        _debounceRefreshTimer?.cancel();
        state = const RoutesListState(isInitialLoading: false);
      }
    });

    if (!_initialized) {
      _initialized = true;
      _subscribeRealtime();
      if (ref.read(authControllerProvider).status == AuthStatus.authenticated) {
        unawaited(Future.microtask(loadInitial));
      } else {
        return const RoutesListState(isInitialLoading: false);
      }
    }

    return const RoutesListState();
  }

  void _subscribeRealtime() {
    final realtime = ref.read(realtimeClientProvider);
    _realtimeSub = realtime.events.listen(_handleRealtimeEvent);
    _offlineSizesSub = ref
        .read(offlinePacksDaoProvider)
        .watchReadySizeBytesByRouteId()
        .listen(_applyOfflineSizes);
  }

  void _applyOfflineSizes(Map<String, int> sizes) {
    _offlineSizes = sizes;
    if (!ref.mounted || state.routes.isEmpty) return;
    final next = state.routes
        .map((r) {
          final size = sizes[r.id];
          if (size != null) {
            return r.copyWith(isOfflineReady: true, offlinePackSizeBytes: size);
          }
          if (r.offlinePackSizeBytes != null) {
            return r.copyWith(
              isOfflineReady: false,
              clearOfflinePackSize: true,
            );
          }
          return r;
        })
        .toList(growable: false);
    state = state.copyWith(routes: next);
  }

  void _handleRealtimeEvent(RealtimeEvent event) {
    switch (event) {
      case RealtimeRouteChangedEvent():
        _scheduleDebouncedRefresh();
      case RealtimeResyncEvent():
        unawaited(refresh(silent: true));
      case RealtimeRouteRemovedEvent(:final routeId):
        unawaited(_handleRouteRemoved(routeId));
      case RealtimePhotoCreatedEvent(:final routeId):
        unawaited(_handlePhotoDelta(routeId, 1));
      case RealtimePhotoDeletedEvent(:final routeId):
        unawaited(_handlePhotoDelta(routeId, -1));
      default:
        break;
    }
  }

  void _scheduleDebouncedRefresh() {
    _debounceRefreshTimer?.cancel();
    _debounceRefreshTimer = Timer(const Duration(milliseconds: 250), () {
      unawaited(refresh(silent: true));
    });
  }

  Future<void> _handleRouteRemoved(String routeId) async {
    try {
      await ref.read(routesDaoProvider).deleteRouteById(routeId);
    } catch (_) {}
    state = state.copyWith(
      routes: state.routes
          .where((r) => r.id != routeId)
          .toList(growable: false),
    );
  }

  Future<void> _handlePhotoDelta(String routeId, int delta) async {
    try {
      await ref.read(routesDaoProvider).adjustPhotoCount(routeId, delta);
    } catch (_) {}
    state = state.copyWith(
      routes: state.routes
          .map(
            (r) => r.id == routeId
                ? r.copyWith(
                    photoCount: (r.photoCount + delta).clamp(0, 100000),
                  )
                : r,
          )
          .toList(growable: false),
    );
  }

  /// Hydrates routes immediately from Drift SQLite, then triggers background refresh.
  Future<void> loadInitial() async {
    final dao = ref.read(routesDaoProvider);
    try {
      final cachedRows = await dao.listRoutes();
      final sizes = await ref
          .read(offlinePacksDaoProvider)
          .listReadySizeBytesByRouteId();
      if (!ref.mounted) return;
      _offlineSizes = sizes;
      final cached = _mapRowsWithSizes(cachedRows, sizes);
      if (cached.isNotEmpty) {
        state = state.copyWith(
          routes: cached,
          isInitialLoading: false,
          isShowingOfflineCache:
              ref.read(authControllerProvider).connectionMode ==
              ConnectionMode.offlineCached,
        );
      }
    } catch (_) {
      // Fall through to network refresh if SQLite read fails.
    }

    if (!ref.mounted) return;
    await refresh(silent: state.routes.isNotEmpty);
  }

  Future<void> refresh({bool silent = false}) async {
    if (!ref.mounted || state.isRefreshing) return;
    if (!silent) {
      state = state.copyWith(isRefreshing: true, errorMessage: null);
    } else {
      state = state.copyWith(isRefreshing: true);
    }

    final api = ref.read(routesApiProvider);
    final dao = ref.read(routesDaoProvider);

    try {
      final routesFuture = api.fetchRoutes();
      final countsFuture = api.fetchPhotoCounts().catchError(
        (_) => <String, int>{},
      );
      final fetchedRoutes = await routesFuture;
      final photoCounts = await countsFuture;
      if (!ref.mounted) return;

      final companions = fetchedRoutes
          .map((r) => routeSummaryToCompanion(r, photoCounts[r.id] ?? 0))
          .toList(growable: false);
      await dao.syncRouteSummaries(companions, photoCounts: photoCounts);
      if (!ref.mounted) return;

      final syncedRows = await dao.listRoutes();
      if (!ref.mounted) return;
      final synced = _mapRowsWithSizes(syncedRows, _offlineSizes);

      state = state.copyWith(
        routes: synced,
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: false,
        errorMessage: null,
      );
    } on ApiError catch (err) {
      if (!ref.mounted) return;
      final hasCached = state.routes.isNotEmpty;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasCached,
        errorMessage: hasCached ? null : err.userMessage,
      );
    } catch (_) {
      if (!ref.mounted) return;
      final hasCached = state.routes.isNotEmpty;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasCached,
        errorMessage: hasCached ? null : 'Nie udało się wczytać listy tras.',
      );
    }
  }

  void setFilter(RouteFilterChip filter) {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter);
  }

  void setSearchQuery(String query) {
    if (state.searchQuery == query) return;
    state = state.copyWith(searchQuery: query);
  }

  void resetFilters() {
    state = state.copyWith(filter: RouteFilterChip.all, searchQuery: '');
  }

  /// Replaces or prepends a single route summary after a detail mutation (PATCH/PUT/copy).
  void upsertRouteInList(RouteSummary updated) {
    final exists = state.routes.any((r) => r.id == updated.id);
    final next = exists
        ? state.routes
              .map(
                (r) => r.id == updated.id
                    ? updated.copyWith(
                        photoCount: r.photoCount,
                        isOfflineReady: r.isOfflineReady,
                      )
                    : r,
              )
              .toList(growable: false)
        : <RouteSummary>[updated, ...state.routes];
    state = state.copyWith(routes: next);
  }

  List<RouteSummary> _mapRowsWithSizes(
    List<CachedRoute> rows,
    Map<String, int> sizes,
  ) {
    return rows
        .map((row) {
          final summary = routeSummaryFromRow(row);
          final size = sizes[summary.id];
          return size != null
              ? summary.copyWith(
                  isOfflineReady: true,
                  offlinePackSizeBytes: size,
                )
              : summary;
        })
        .toList(growable: false);
  }

  /// Removes a route immediately after delete or leave-shared-route.
  void removeRouteFromList(String routeId) {
    state = state.copyWith(
      routes: state.routes
          .where((r) => r.id != routeId)
          .toList(growable: false),
    );
  }
}
