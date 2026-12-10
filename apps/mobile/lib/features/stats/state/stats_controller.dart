import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/db/daos/stats_dao.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../api/stats_api.dart';
import '../model/stats_models.dart';

const Object _statsSentinel = Object();

/// Immutable state owned by [StatsController].
@immutable
class StatsState {
  const StatsState({
    this.scope = StatsScope.all,
    this.year,
    this.stats,
    this.isInitialLoading = true,
    this.isRefreshing = false,
    this.isShowingOfflineCache = false,
    this.errorMessage,
  });

  final StatsScope scope;
  final int? year;
  final RouteStats? stats;
  final bool isInitialLoading;
  final bool isRefreshing;
  final bool isShowingOfflineCache;
  final String? errorMessage;

  bool get hasActiveFilters => scope != StatsScope.all || year != null;

  StatsState copyWith({
    StatsScope? scope,
    Object? year = _statsSentinel,
    Object? stats = _statsSentinel,
    bool? isInitialLoading,
    bool? isRefreshing,
    bool? isShowingOfflineCache,
    Object? errorMessage = _statsSentinel,
  }) {
    return StatsState(
      scope: scope ?? this.scope,
      year: identical(year, _statsSentinel) ? this.year : year as int?,
      stats: identical(stats, _statsSentinel)
          ? this.stats
          : stats as RouteStats?,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isShowingOfflineCache:
          isShowingOfflineCache ?? this.isShowingOfflineCache,
      errorMessage: identical(errorMessage, _statsSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

final statsControllerProvider = NotifierProvider<StatsController, StatsState>(
  StatsController.new,
);

/// Offline-first controller for `"Statystyki"`: hydrates cached `(scope, year)` snapshots
/// from Drift SQLite immediately, refreshes `GET /routes/stats`, and reacts to live `/ws`.
class StatsController extends Notifier<StatsState> {
  StreamSubscription<RealtimeEvent>? _wsSub;
  Timer? _debounceTimer;
  int _loadSeq = 0;
  bool _initialized = false;

  @override
  StatsState build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      unawaited(_wsSub?.cancel());
      _wsSub = null;
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      final becameAuth =
          prev?.status != AuthStatus.authenticated &&
          next.status == AuthStatus.authenticated;
      final reconnected =
          next.status == AuthStatus.authenticated &&
          prev?.connectionMode != ConnectionMode.online &&
          next.connectionMode == ConnectionMode.online;
      if (becameAuth || reconnected) {
        unawaited(loadForCurrentFilter(silent: state.stats != null));
      } else if (next.status == AuthStatus.unauthenticated) {
        _debounceTimer?.cancel();
        state = const StatsState(isInitialLoading: false);
      }
    });

    if (!_initialized) {
      _initialized = true;
      _wsSub = ref.read(realtimeClientProvider).events.listen((event) {
        if (event is RealtimeRouteChangedEvent ||
            event is RealtimeRouteRemovedEvent ||
            event is RealtimeResyncEvent) {
          _scheduleSilentRefresh();
        }
      });
      if (ref.read(authControllerProvider).status == AuthStatus.authenticated) {
        unawaited(Future.microtask(loadForCurrentFilter));
      } else {
        return const StatsState(isInitialLoading: false);
      }
    }

    return const StatsState();
  }

  void _scheduleSilentRefresh() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      if (ref.mounted) unawaited(refresh(silent: true));
    });
  }

  Future<void> setScope(StatsScope nextScope) async {
    if (state.scope == nextScope) return;
    state = state.copyWith(scope: nextScope, errorMessage: null);
    await loadForCurrentFilter();
  }

  Future<void> setYear(int? nextYear) async {
    if (state.year == nextYear) return;
    state = state.copyWith(year: nextYear, errorMessage: null);
    await loadForCurrentFilter();
  }

  Future<void> clearFilters() async {
    if (!state.hasActiveFilters) return;
    state = state.copyWith(
      scope: StatsScope.all,
      year: null,
      errorMessage: null,
    );
    await loadForCurrentFilter();
  }

  /// Hydrates `(scope, year)` from Drift SQLite first, then fetches fresh stats online.
  Future<void> loadForCurrentFilter({bool silent = false}) async {
    final seq = ++_loadSeq;
    final scope = state.scope;
    final year = state.year;

    RouteStats? cached;
    try {
      final row = await ref
          .read(statsDaoProvider)
          .getSnapshot(scope: scope.wireValue, year: year);
      if (row != null) cached = tryDecodeRouteStatsCache(row.payloadJson);
    } catch (_) {}

    if (!ref.mounted || seq != _loadSeq) return;

    if (cached != null) {
      state = state.copyWith(
        stats: cached,
        isInitialLoading: false,
        isShowingOfflineCache:
            ref.read(authControllerProvider).connectionMode ==
            ConnectionMode.offlineCached,
        errorMessage: null,
      );
    } else if (!silent) {
      state = state.copyWith(
        isInitialLoading: state.stats == null,
        errorMessage: null,
      );
    }

    await refresh(silent: cached != null || silent, expectedSeq: seq);
  }

  Future<void> refresh({bool silent = false, int? expectedSeq}) async {
    final seq = expectedSeq ?? ++_loadSeq;
    final scope = state.scope;
    final year = state.year;

    if (!silent) {
      state = state.copyWith(isRefreshing: true, errorMessage: null);
    } else {
      state = state.copyWith(isRefreshing: true);
    }

    try {
      final res = await ref
          .read(statsApiProvider)
          .fetchStats(scope: scope, year: year);
      if (!ref.mounted || seq != _loadSeq) return;

      await ref
          .read(statsDaoProvider)
          .saveSnapshot(
            scope: scope.wireValue,
            year: year,
            payloadJson: res.rawJson,
          );
      if (!ref.mounted || seq != _loadSeq) return;

      state = state.copyWith(
        stats: res.stats,
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: false,
        errorMessage: null,
      );
    } on ApiError catch (err) {
      if (!ref.mounted || seq != _loadSeq) return;
      final hasMatchingCache =
          state.stats != null &&
          state.stats!.scope == scope &&
          state.stats!.year == year;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasMatchingCache,
        errorMessage: hasMatchingCache ? null : err.userMessage,
      );
    } catch (_) {
      if (!ref.mounted || seq != _loadSeq) return;
      final hasMatchingCache =
          state.stats != null &&
          state.stats!.scope == scope &&
          state.stats!.year == year;
      state = state.copyWith(
        isInitialLoading: false,
        isRefreshing: false,
        isShowingOfflineCache: hasMatchingCache,
        errorMessage: hasMatchingCache
            ? null
            : 'Nie udało się wczytać statystyk.',
      );
    }
  }
}
