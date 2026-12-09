import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../api/routes_api.dart';
import '../model/route_models.dart';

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
  Timer? _debounceRefreshTimer;
  bool _initialized = false;

  @override
  RoutesListState build() {
    ref.onDispose(() {
      _debounceRefreshTimer?.cancel();
      _debounceRefreshTimer = null;
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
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
      final cached = cachedRows
          .map(routeSummaryFromRow)
          .toList(growable: false);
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

    await refresh(silent: state.routes.isNotEmpty);
  }

  Future<void> refresh({bool silent = false}) async {
    if (state.isRefreshing) return;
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

      final companions = fetchedRoutes
          .map((r) => routeSummaryToCompanion(r, photoCounts[r.id] ?? 0))
          .toList(growable: false);
      await dao.syncRouteSummaries(companions, photoCounts: photoCounts);

      final syncedRows = await dao.listRoutes();
      final synced = syncedRows
          .map(routeSummaryFromRow)
          .toList(growable: false);

      state = state.copyWith(
        routes: synced,
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: false,
        errorMessage: null,
      );
    } on ApiError catch (err) {
      final hasCached = state.routes.isNotEmpty;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasCached,
        errorMessage: hasCached ? null : err.userMessage,
      );
    } catch (_) {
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
}

/// Maps a Drift `CachedRoute` row into the pure immutable `RouteSummary` model.
RouteSummary routeSummaryFromRow(CachedRoute row) {
  List<String> tags = const <String>[];
  try {
    final decoded = jsonDecode(row.tagsJson);
    if (decoded is List<dynamic>) {
      tags = decoded.whereType<String>().toList(growable: false);
    }
  } catch (_) {}

  return RouteSummary(
    id: row.id,
    name: row.name,
    distanceKm: row.distanceKm,
    createdAt: row.createdAt,
    ascentM: row.ascentM,
    tags: tags,
    plannedForPrint: row.plannedForPrint,
    excludeFromStats: row.excludeFromStats,
    printCount: row.printCount,
    thumbnailPath: row.thumbnailPath,
    tripDate: row.tripDate,
    accessRole: parseRouteAccessRole(row.accessRole),
    ownerUsername: row.ownerUsername,
    ownerDisplayName: row.ownerDisplayName,
    sharedWithCount: row.sharedWithCount,
    photoCount: row.photoCount,
    isOfflineReady: row.isOfflineReady,
  );
}

/// Maps a `RouteSummary` domain model into a Drift upsert companion.
CachedRoutesCompanion routeSummaryToCompanion(
  RouteSummary route,
  int photoCount,
) {
  return CachedRoutesCompanion.insert(
    id: route.id,
    name: route.name,
    distanceKm: route.distanceKm,
    ascentM: Value(route.ascentM),
    createdAt: route.createdAt,
    tripDate: Value(route.tripDate),
    tagsJson: Value(jsonEncode(route.tags)),
    plannedForPrint: Value(route.plannedForPrint),
    excludeFromStats: Value(route.excludeFromStats),
    printCount: Value(route.printCount),
    thumbnailPath: Value(route.thumbnailPath),
    accessRole: Value(serializeRouteAccessRole(route.accessRole)),
    ownerUsername: Value(route.ownerUsername),
    ownerDisplayName: Value(route.ownerDisplayName),
    sharedWithCount: Value(route.sharedWithCount),
    photoCount: Value(photoCount),
  );
}
