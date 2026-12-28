import 'package:flutter/foundation.dart';

import '../../../shared/db/app_database.dart';
import '../../../shared/platform/connectivity_adapter.dart';
import '../model/photo_models.dart';

/// Immutable state exposed by [PhotoUploadQueueController].
@immutable
class PhotoQueueState {
  const PhotoQueueState({
    this.items = const <PendingPhotoUploadItem>[],
    this.wifiOnly = false,
    this.isSyncing = false,
    this.transport = NetworkTransport.wifi,
    this.progressById = const <String, double>{},
  });

  final List<PendingPhotoUploadItem> items;
  final bool wifiOnly;
  final bool isSyncing;
  final NetworkTransport transport;
  final Map<String, double> progressById;

  int get pendingCount => items.length;

  bool get isWaitingForWifi =>
      wifiOnly &&
      transport == NetworkTransport.cellular &&
      items.any((i) => !i.isWaitingForRoute);

  List<PendingPhotoUploadItem> itemsForRoute(String routeId) =>
      items.where((i) => i.routeId == routeId).toList(growable: false);

  List<PendingPhotoUploadItem> itemsForRecording(String sessionId) => items
      .where((i) => i.localRecordingId == sessionId)
      .toList(growable: false);

  List<MapPhotoPin> pinsForRecording(String sessionId) {
    return [
      for (final item in items)
        if (item.localRecordingId == sessionId && item.coord != null)
          MapPhotoPin(id: item.id, coord: item.coord!, pendingUpload: item),
    ];
  }

  List<MapPhotoPin> pinsForRoute(String routeId) {
    return [
      for (final item in items)
        if (item.routeId == routeId && item.coord != null)
          MapPhotoPin(id: item.id, coord: item.coord!, pendingUpload: item),
    ];
  }

  PhotoQueueState copyWith({
    List<PendingPhotoUploadItem>? items,
    bool? wifiOnly,
    bool? isSyncing,
    NetworkTransport? transport,
    Map<String, double>? progressById,
  }) {
    return PhotoQueueState(
      items: items ?? this.items,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      isSyncing: isSyncing ?? this.isSyncing,
      transport: transport ?? this.transport,
      progressById: progressById ?? this.progressById,
    );
  }
}

/// Computes capped exponential retry backoff for transient photo upload errors.
Duration computePhotoRetryBackoff(int attempts) {
  const steps = <int>[5, 20, 60, 180, 300];
  final idx = (attempts - 1).clamp(0, steps.length - 1);
  return Duration(seconds: steps[idx]);
}

/// Maps Drift [PendingPhotoUpload] rows into immutable domain models with live progress.
List<PendingPhotoUploadItem> mapPendingPhotoRows(
  List<PendingPhotoUpload> rows,
  Map<String, double> progressById,
) {
  return rows
      .map(
        (r) => PendingPhotoUploadItem(
          id: r.id,
          localFilePath: r.localFilePath,
          originalFilename: r.originalFilename,
          routeId: r.routeId,
          localRecordingId: r.localRecordingId,
          lon: r.lon,
          lat: r.lat,
          tzOffsetMinutes: r.tzOffsetMinutes,
          takenAt: r.takenAt,
          status: parsePendingPhotoStatus(r.status),
          attempts: r.attempts,
          nextRetryAt: r.nextRetryAt,
          lastError: r.lastError,
          createdAt: r.createdAt,
          uploadProgress: progressById[r.id],
        ),
      )
      .toList(growable: false);
}

/// Appends [created] items whose IDs are not already present in [existing].
List<PendingPhotoUploadItem> appendUniquePendingPhotos(
  List<PendingPhotoUploadItem> existing,
  List<PendingPhotoUploadItem> created,
) {
  final existingIds = existing.map((item) => item.id).toSet();
  final toAppend = created
      .where((item) => !existingIds.contains(item.id))
      .toList(growable: false);
  return toAppend.isEmpty ? existing : [...existing, ...toAppend];
}

/// Returns a copy of [items] with live uploading progress updated for [id].
List<PendingPhotoUploadItem> updatePendingPhotoProgress(
  List<PendingPhotoUploadItem> items,
  String id,
  double progress,
) {
  return [
    for (final item in items)
      item.id == id
          ? PendingPhotoUploadItem(
              id: item.id,
              localFilePath: item.localFilePath,
              originalFilename: item.originalFilename,
              routeId: item.routeId,
              localRecordingId: item.localRecordingId,
              lon: item.lon,
              lat: item.lat,
              tzOffsetMinutes: item.tzOffsetMinutes,
              takenAt: item.takenAt,
              status: PendingPhotoStatus.uploading,
              attempts: item.attempts,
              nextRetryAt: item.nextRetryAt,
              lastError: item.lastError,
              createdAt: item.createdAt,
              uploadProgress: progress,
            )
          : item,
  ];
}
