import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/recordings_dao.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../../photos/model/photo_models.dart';
import '../../photos/state/photo_upload_queue.dart';

/// Immutable representation of a queued recorded/imported route upload.
@immutable
class PendingRouteItem {
  const PendingRouteItem({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.status,
    required this.attempts,
    this.lastError,
    required this.createdAt,
  });

  final String id;
  final String name;
  final double distanceKm;
  final String status;
  final int attempts;
  final String? lastError;
  final DateTime createdAt;

  bool get isFailed => status == 'failed';
  bool get isUploading => status == 'uploading';
}

/// Combined state for `SyncQueueScreen` in `Profil`.
@immutable
class SyncQueueState {
  const SyncQueueState({
    this.pendingRoutes = const <PendingRouteItem>[],
    this.pendingPhotos = const <PendingPhotoUploadItem>[],
    this.wifiOnlyPhotos = false,
    this.isWaitingForWifi = false,
    this.isSyncing = false,
  });

  final List<PendingRouteItem> pendingRoutes;
  final List<PendingPhotoUploadItem> pendingPhotos;
  final bool wifiOnlyPhotos;
  final bool isWaitingForWifi;
  final bool isSyncing;

  int get totalPendingCount => pendingRoutes.length + pendingPhotos.length;
  bool get isEmpty => pendingRoutes.isEmpty && pendingPhotos.isEmpty;

  SyncQueueState copyWith({
    List<PendingRouteItem>? pendingRoutes,
    List<PendingPhotoUploadItem>? pendingPhotos,
    bool? wifiOnlyPhotos,
    bool? isWaitingForWifi,
    bool? isSyncing,
  }) {
    return SyncQueueState(
      pendingRoutes: pendingRoutes ?? this.pendingRoutes,
      pendingPhotos: pendingPhotos ?? this.pendingPhotos,
      wifiOnlyPhotos: wifiOnlyPhotos ?? this.wifiOnlyPhotos,
      isWaitingForWifi: isWaitingForWifi ?? this.isWaitingForWifi,
      isSyncing: isSyncing ?? this.isSyncing,
    );
  }
}

final syncQueueControllerProvider =
    NotifierProvider<SyncQueueController, SyncQueueState>(
      SyncQueueController.new,
    );

/// Unified controller aggregating pending route uploads and pending photo uploads.
class SyncQueueController extends Notifier<SyncQueueState> {
  StreamSubscription<List<PendingRouteUpload>>? _routesSub;
  List<PendingRouteItem> _routeItems = const <PendingRouteItem>[];
  bool _initialized = false;

  @override
  SyncQueueState build() {
    ref.onDispose(() {
      unawaited(_routesSub?.cancel());
      _routesSub = null;
    });

    final photoQueue = ref.watch(photoUploadQueueProvider);
    final recSyncing = ref.watch(
      gpsRecorderControllerProvider.select((s) => s.isSyncingUploads),
    );

    if (!_initialized) {
      _initialized = true;
      _routesSub = ref.read(recordingsDaoProvider).watchPendingUploads().listen(
        (rows) {
          _routeItems = rows
              .map(
                (r) => PendingRouteItem(
                  id: r.id,
                  name: r.name,
                  distanceKm: r.distanceKm,
                  status: r.status,
                  attempts: r.attempts,
                  lastError: r.lastError,
                  createdAt: r.createdAt,
                ),
              )
              .toList(growable: false);
          if (ref.mounted) {
            state = state.copyWith(pendingRoutes: _routeItems);
          }
        },
        onError: (_) {},
      );
    }

    return SyncQueueState(
      pendingRoutes: _routeItems,
      pendingPhotos: photoQueue.items,
      wifiOnlyPhotos: photoQueue.wifiOnly,
      isWaitingForWifi: photoQueue.isWaitingForWifi,
      isSyncing: photoQueue.isSyncing || recSyncing,
    );
  }

  Future<void> setWifiOnlyPhotos(bool value) =>
      ref.read(photoUploadQueueProvider.notifier).setWifiOnly(value);

  Future<void> syncAllNow() async {
    await ref
        .read(gpsRecorderControllerProvider.notifier)
        .flushPendingUploads();
    await ref.read(photoUploadQueueProvider.notifier).flushPending(force: true);
  }

  Future<void> retryRoute(String id) async {
    await ref
        .read(recordingsDaoProvider)
        .markUploadAttempt(id: id, status: 'pending', attempts: 0);
    await ref
        .read(gpsRecorderControllerProvider.notifier)
        .flushPendingUploads();
    await ref.read(photoUploadQueueProvider.notifier).flushPending(force: true);
  }

  Future<void> cancelRoute(String id) async {
    await ref.read(recordingsDaoProvider).deleteUpload(id);
  }

  Future<void> retryPhoto(String id) =>
      ref.read(photoUploadQueueProvider.notifier).retryUpload(id);

  Future<void> cancelPhoto(String id) =>
      ref.read(photoUploadQueueProvider.notifier).cancelUpload(id);
}
