import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/api/realtime_client.dart';
import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/photos_dao.dart';
import '../../../shared/platform/photo_picker_adapter.dart';
import '../api/photos_api.dart';
import '../model/photo_models.dart';
import 'photo_upload_queue.dart';
import 'route_photos_state.dart';

export 'route_photos_state.dart';

final routePhotosControllerProvider = NotifierProvider.autoDispose
    .family<RoutePhotosController, RoutePhotosState, String>(
      RoutePhotosController.new,
    );

/// Offline-first controller for a route's photo gallery, live WebSocket status swaps
/// (`photo_created`, `photo_ready`, `photo_failed`, `photo_updated`, `photo_deleted`,
/// `photos_matched`), pin updates, deletion, and GPX timestamp matching.
class RoutePhotosController extends Notifier<RoutePhotosState> {
  RoutePhotosController(this.routeId);

  final String routeId;
  StreamSubscription<RealtimeEvent>? _wsSub;
  StreamSubscription<RoutePhoto>? _queueSub;
  bool _initialized = false;

  @override
  RoutePhotosState build() {
    ref.onDispose(() {
      unawaited(_wsSub?.cancel());
      _wsSub = null;
      unawaited(_queueSub?.cancel());
      _queueSub = null;
    });

    final headers = ref.read(photosApiProvider).buildImageHeaders();

    if (!_initialized) {
      _initialized = true;
      _wsSub = ref
          .read(realtimeClientProvider)
          .events
          .listen(_handleRealtimeEvent);
      _queueSub = ref
          .read(photoUploadQueueProvider.notifier)
          .uploadedPhotos
          .listen((photo) {
            if (photo.routeId == routeId && ref.mounted) {
              _upsertPhoto(photo);
            }
          });
      unawaited(Future.microtask(loadInitial));
    }

    return RoutePhotosState(routeId: routeId, imageHeaders: headers);
  }

  Future<void> loadInitial() async {
    final dao = ref.read(photosDaoProvider);
    final api = ref.read(photosApiProvider);
    try {
      final cachedRows = await dao.listCachedRoutePhotos(routeId);
      if (!ref.mounted) return;
      final cached = <RoutePhoto>[];
      for (final row in cachedRows) {
        final decoded = tryDecodeRoutePhotoCache(
          row.payloadJson,
          resolveUrl: api.resolveUrl,
        );
        if (decoded != null) cached.add(decoded);
      }
      if (cached.isNotEmpty) {
        state = state.copyWith(photos: cached, isLoading: false);
      }
    } catch (_) {}

    if (!ref.mounted) return;
    await refresh(silent: state.photos.isNotEmpty);
  }

  Future<void> refresh({bool silent = false}) async {
    final api = ref.read(photosApiProvider);
    final dao = ref.read(photosDaoProvider);
    if (!silent) {
      state = state.copyWith(
        isLoading: state.photos.isEmpty,
        errorMessage: null,
        imageHeaders: api.buildImageHeaders(),
      );
    }
    try {
      final fetched = await api.fetchRoutePhotos(routeId);
      if (!ref.mounted) return;
      await dao.replaceCachedRoutePhotos(
        routeId,
        fetched
            .map(
              (p) => CachedRoutePhotosCompanion.insert(
                id: p.id,
                routeId: routeId,
                payloadJson: encodeRoutePhotoCache(p),
              ),
            )
            .toList(growable: false),
      );
      if (!ref.mounted) return;
      state = state.copyWith(
        photos: fetched,
        isLoading: false,
        errorMessage: null,
        imageHeaders: api.buildImageHeaders(),
      );
    } on ApiError catch (err) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: state.photos.isNotEmpty ? null : err.userMessage,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: state.photos.isNotEmpty
            ? null
            : 'Nie udało się wczytać zdjęć.',
      );
    }
  }

  Future<int> captureFromCamera({double? lon, double? lat}) async {
    final file = await ref.read(photoPickerAdapterProvider).captureFromCamera();
    if (file == null || !ref.mounted) return 0;
    await ref
        .read(photoUploadQueueProvider.notifier)
        .enqueuePhoto(file: file, routeId: routeId, lon: lon, lat: lat);
    return 1;
  }

  Future<int> pickFromGallery() async {
    final files = await ref.read(photoPickerAdapterProvider).pickFromGallery();
    if (files.isEmpty || !ref.mounted) return 0;
    final queue = ref.read(photoUploadQueueProvider.notifier);
    for (final file in files) {
      await queue.enqueuePhoto(file: file, routeId: routeId);
    }
    return files.length;
  }

  Future<RoutePhoto> updatePhotoLocation(
    String photoId, {
    double? lon,
    double? lat,
    bool clearLocation = false,
  }) async {
    state = state.copyWith(isMutating: true);
    try {
      final updated = await ref
          .read(photosApiProvider)
          .updateRoutePhoto(
            routeId,
            photoId,
            lon: lon,
            lat: lat,
            clearLocation: clearLocation,
          );
      await _persistUpsert(updated);
      if (ref.mounted) _upsertPhoto(updated);
      return updated;
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<void> deletePhoto(String photoId) async {
    state = state.copyWith(isMutating: true);
    try {
      await ref.read(photosApiProvider).deleteRoutePhoto(routeId, photoId);
      await ref.read(photosDaoProvider).deleteCachedRoutePhoto(photoId);
      if (ref.mounted) _removePhoto(photoId);
    } finally {
      if (ref.mounted) state = state.copyWith(isMutating: false);
    }
  }

  Future<MatchPhotosResult> matchPhotosToGpx({
    int timeOffsetSecs = 0,
    bool overwriteGpxMatches = false,
  }) async {
    state = state.copyWith(isMatchingGpx: true);
    try {
      final res = await ref
          .read(photosApiProvider)
          .matchRoutePhotos(
            routeId,
            timeOffsetSecs: timeOffsetSecs,
            overwriteGpxMatches: overwriteGpxMatches,
          );
      if (!ref.mounted) return res;
      await ref
          .read(photosDaoProvider)
          .replaceCachedRoutePhotos(
            routeId,
            res.photos
                .map(
                  (p) => CachedRoutePhotosCompanion.insert(
                    id: p.id,
                    routeId: routeId,
                    payloadJson: encodeRoutePhotoCache(p),
                  ),
                )
                .toList(growable: false),
          );
      if (ref.mounted) {
        state = state.copyWith(photos: res.photos, isMatchingGpx: false);
      }
      return res;
    } finally {
      if (ref.mounted) state = state.copyWith(isMatchingGpx: false);
    }
  }

  void _handleRealtimeEvent(RealtimeEvent event) {
    if (!ref.mounted) return;
    final api = ref.read(photosApiProvider);
    switch (event) {
      case RealtimePhotoCreatedEvent(:final routeId, :final photoPayload)
          when routeId == this.routeId:
        final parsed = api.mapPhotoFromEventPayload(photoPayload);
        if (parsed != null) {
          unawaited(_persistUpsert(parsed));
          _upsertPhoto(parsed);
        } else {
          unawaited(refresh(silent: true));
        }
      case RealtimePhotoReadyEvent(:final routeId, :final photoPayload)
          when routeId == this.routeId:
        final parsed = api.mapPhotoFromEventPayload(photoPayload);
        if (parsed != null) {
          unawaited(_persistUpsert(parsed));
          _upsertPhoto(parsed);
        } else {
          unawaited(refresh(silent: true));
        }
      case RealtimePhotoUpdatedEvent(:final routeId, :final photoPayload)
          when routeId == this.routeId:
        final parsed = api.mapPhotoFromEventPayload(photoPayload);
        if (parsed != null) {
          unawaited(_persistUpsert(parsed));
          _upsertPhoto(parsed);
        } else {
          unawaited(refresh(silent: true));
        }
      case RealtimePhotoFailedEvent(
            :final routeId,
            :final photoId,
            :final error,
          )
          when routeId == this.routeId:
        state = state.copyWith(
          photos: [
            for (final p in state.photos)
              p.id == photoId
                  ? p.copyWith(
                      status: PhotoProcessingStatus.failed,
                      processingError: error,
                    )
                  : p,
          ],
        );
      case RealtimePhotoDeletedEvent(:final routeId, :final photoId)
          when routeId == this.routeId:
        unawaited(ref.read(photosDaoProvider).deleteCachedRoutePhoto(photoId));
        _removePhoto(photoId);
      case RealtimePhotosMatchedEvent(:final routeId)
          when routeId == this.routeId:
        unawaited(refresh(silent: true));
      case RealtimeResyncEvent():
        unawaited(refresh(silent: true));
      default:
        break;
    }
  }

  void _upsertPhoto(RoutePhoto incoming) {
    final idx = state.photos.indexWhere((p) => p.id == incoming.id);
    final next = idx >= 0
        ? [
            for (var i = 0; i < state.photos.length; i++)
              i == idx ? incoming : state.photos[i],
          ]
        : <RoutePhoto>[...state.photos, incoming];
    state = state.copyWith(photos: next);
  }

  void _removePhoto(String photoId) {
    state = state.copyWith(
      photos: state.photos
          .where((p) => p.id != photoId)
          .toList(growable: false),
    );
  }

  Future<void> _persistUpsert(RoutePhoto photo) async {
    try {
      await ref
          .read(photosDaoProvider)
          .upsertCachedRoutePhoto(
            CachedRoutePhotosCompanion.insert(
              id: photo.id,
              routeId: routeId,
              payloadJson: encodeRoutePhotoCache(photo),
            ),
          );
    } catch (_) {}
  }
}
