import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../api/places_api.dart';
import '../model/map_models.dart';

const Object _searchSentinel = Object();

@immutable
class PlaceSearchState {
  const PlaceSearchState({
    this.query = '',
    this.results = const <PlaceResult>[],
    this.recent = const <PlaceResult>[],
    this.indexed = true,
    this.isLoading = false,
    this.isLoadingRecent = false,
    this.errorMessage,
  });

  final String query;
  final List<PlaceResult> results;
  final List<PlaceResult> recent;
  final bool indexed;
  final bool isLoading;
  final bool isLoadingRecent;
  final String? errorMessage;

  String get trimmedQuery => query.trim();

  bool get showingRecent => trimmedQuery.length < 2;

  List<PlaceResult> get visibleItems => showingRecent ? recent : results;

  PlaceSearchState copyWith({
    String? query,
    List<PlaceResult>? results,
    List<PlaceResult>? recent,
    bool? indexed,
    bool? isLoading,
    bool? isLoadingRecent,
    Object? errorMessage = _searchSentinel,
  }) {
    return PlaceSearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      recent: recent ?? this.recent,
      indexed: indexed ?? this.indexed,
      isLoading: isLoading ?? this.isLoading,
      isLoadingRecent: isLoadingRecent ?? this.isLoadingRecent,
      errorMessage: identical(errorMessage, _searchSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

final placeSearchControllerProvider =
    NotifierProvider<PlaceSearchController, PlaceSearchState>(
      PlaceSearchController.new,
    );

/// Manages debounced `/places/search` queries and `/places/recent` history.
class PlaceSearchController extends Notifier<PlaceSearchState> {
  Timer? _debounce;
  int _requestId = 0;

  @override
  PlaceSearchState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _debounce = null;
    });
    return const PlaceSearchState();
  }

  Future<void> loadRecent() async {
    state = state.copyWith(isLoadingRecent: true, errorMessage: null);
    try {
      final items = await ref.read(placesApiProvider).listRecentPlaces();
      state = state.copyWith(recent: items, isLoadingRecent: false);
    } on ApiError catch (err) {
      state = state.copyWith(
        isLoadingRecent: false,
        errorMessage: err.userMessage,
      );
    } catch (_) {
      state = state.copyWith(isLoadingRecent: false);
    }
  }

  void updateQuery(String nextQuery) {
    _debounce?.cancel();
    final trimmed = nextQuery.trim();
    if (trimmed.length < 2) {
      _requestId++;
      state = state.copyWith(
        query: nextQuery,
        results: const <PlaceResult>[],
        indexed: true,
        isLoading: false,
        errorMessage: null,
      );
      return;
    }

    state = state.copyWith(
      query: nextQuery,
      isLoading: true,
      errorMessage: null,
    );
    final seq = ++_requestId;
    _debounce = Timer(const Duration(milliseconds: 200), () {
      unawaited(_executeSearch(trimmed, seq));
    });
  }

  Future<void> _executeSearch(String query, int seq) async {
    try {
      final res = await ref
          .read(placesApiProvider)
          .searchPlaces(query, limit: 12);
      if (seq != _requestId) return;
      state = state.copyWith(
        results: res.items,
        indexed: res.indexed,
        isLoading: false,
        errorMessage: null,
      );
    } on ApiError catch (err) {
      if (seq != _requestId) return;
      state = state.copyWith(
        results: const <PlaceResult>[],
        isLoading: false,
        errorMessage: err.userMessage,
      );
    } catch (_) {
      if (seq != _requestId) return;
      state = state.copyWith(
        results: const <PlaceResult>[],
        isLoading: false,
        errorMessage: 'Nie udało się wyszukać miejsc.',
      );
    }
  }

  void clearQuery() {
    _debounce?.cancel();
    _requestId++;
    state = state.copyWith(
      query: '',
      results: const <PlaceResult>[],
      indexed: true,
      isLoading: false,
      errorMessage: null,
    );
  }

  Future<void> removeRecent(String placeId) async {
    final prev = state.recent;
    state = state.copyWith(
      recent: prev.where((item) => item.id != placeId).toList(growable: false),
    );
    try {
      await ref.read(placesApiProvider).deleteRecentPlace(placeId);
    } catch (_) {
      state = state.copyWith(recent: prev);
    }
  }

  Future<void> clearRecent() async {
    final prev = state.recent;
    state = state.copyWith(recent: const <PlaceResult>[]);
    try {
      await ref.read(placesApiProvider).clearRecentPlaces();
    } catch (_) {
      state = state.copyWith(recent: prev);
    }
  }

  void upsertLocalRecent(PlaceResult place) {
    final updated = <PlaceResult>[
      place,
      ...state.recent.where((item) => item.id != place.id),
    ].take(10).toList(growable: false);
    state = state.copyWith(recent: updated);
  }
}
