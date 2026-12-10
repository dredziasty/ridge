import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';

/// Server-side async processing lifecycle for an uploaded route photo.
enum PhotoProcessingStatus { pending, processing, ready, failed }

PhotoProcessingStatus parsePhotoStatus(String? raw) {
  return switch (raw) {
    'pending' => PhotoProcessingStatus.pending,
    'processing' => PhotoProcessingStatus.processing,
    'failed' => PhotoProcessingStatus.failed,
    _ => PhotoProcessingStatus.ready,
  };
}

String serializePhotoStatus(PhotoProcessingStatus status) {
  return switch (status) {
    PhotoProcessingStatus.pending => 'pending',
    PhotoProcessingStatus.processing => 'processing',
    PhotoProcessingStatus.ready => 'ready',
    PhotoProcessingStatus.failed => 'failed',
  };
}

/// Origin of a photo's geographic coordinates.
enum PhotoLocationSource { exif, gpxTime, manual, none }

PhotoLocationSource parsePhotoLocationSource(String? raw) {
  return switch (raw) {
    'exif' => PhotoLocationSource.exif,
    'gpx_time' => PhotoLocationSource.gpxTime,
    'manual' => PhotoLocationSource.manual,
    _ => PhotoLocationSource.none,
  };
}

String serializePhotoLocationSource(PhotoLocationSource source) {
  return switch (source) {
    PhotoLocationSource.exif => 'exif',
    PhotoLocationSource.gpxTime => 'gpx_time',
    PhotoLocationSource.manual => 'manual',
    PhotoLocationSource.none => 'none',
  };
}

extension PhotoLocationSourceLabels on PhotoLocationSource {
  String get polishLabel => switch (this) {
    PhotoLocationSource.exif => 'GPS z aparatu',
    PhotoLocationSource.gpxTime => 'Ślad GPX',
    PhotoLocationSource.manual => 'Ręcznie na mapie',
    PhotoLocationSource.none => 'Brak lokalizacji',
  };
}

/// Immutable domain model for a server-managed route photo.
@immutable
class RoutePhoto {
  const RoutePhoto({
    required this.id,
    required this.routeId,
    this.uploadedBy,
    this.uploaderDisplayName = '',
    this.originalFilename = '',
    this.status = PhotoProcessingStatus.ready,
    this.processingError,
    this.width = 0,
    this.height = 0,
    this.sizeBytes = 0,
    this.takenAt,
    this.lon,
    this.lat,
    this.locationSource = PhotoLocationSource.none,
    this.url,
    this.thumbUrl,
    this.originalUrl,
    this.originalSizeBytes,
    this.originalMime,
    required this.createdAt,
  });

  final String id;
  final String routeId;
  final String? uploadedBy;
  final String uploaderDisplayName;
  final String originalFilename;
  final PhotoProcessingStatus status;
  final String? processingError;
  final int width;
  final int height;
  final int sizeBytes;
  final String? takenAt;
  final double? lon;
  final double? lat;
  final PhotoLocationSource locationSource;
  final String? url;
  final String? thumbUrl;
  final String? originalUrl;
  final int? originalSizeBytes;
  final String? originalMime;
  final String createdAt;

  bool get isReady => status == PhotoProcessingStatus.ready;
  bool get isProcessing =>
      status == PhotoProcessingStatus.pending ||
      status == PhotoProcessingStatus.processing;
  bool get isFailed => status == PhotoProcessingStatus.failed;
  bool get hasLocation => lon != null && lat != null;

  GeoCoord? get coord =>
      lon != null && lat != null ? GeoCoord(lon: lon!, lat: lat!) : null;

  RoutePhoto copyWith({
    PhotoProcessingStatus? status,
    String? processingError,
    double? lon,
    double? lat,
    bool clearLocation = false,
    PhotoLocationSource? locationSource,
    String? url,
    String? thumbUrl,
  }) {
    return RoutePhoto(
      id: id,
      routeId: routeId,
      uploadedBy: uploadedBy,
      uploaderDisplayName: uploaderDisplayName,
      originalFilename: originalFilename,
      status: status ?? this.status,
      processingError: processingError ?? this.processingError,
      width: width,
      height: height,
      sizeBytes: sizeBytes,
      takenAt: takenAt,
      lon: clearLocation ? null : (lon ?? this.lon),
      lat: clearLocation ? null : (lat ?? this.lat),
      locationSource: clearLocation
          ? PhotoLocationSource.none
          : (locationSource ?? this.locationSource),
      url: url ?? this.url,
      thumbUrl: thumbUrl ?? this.thumbUrl,
      originalUrl: originalUrl,
      originalSizeBytes: originalSizeBytes,
      originalMime: originalMime,
      createdAt: createdAt,
    );
  }
}

/// Result of `POST /routes/{id}/photos/match-gpx`.
@immutable
class MatchPhotosResult {
  const MatchPhotosResult({required this.matchedCount, required this.photos});

  final int matchedCount;
  final List<RoutePhoto> photos;
}

/// Upload queue lifecycle state for an offline captured or picked photo.
enum PendingPhotoStatus { queued, uploading, failed }

PendingPhotoStatus parsePendingPhotoStatus(String? raw) {
  return switch (raw) {
    'uploading' => PendingPhotoStatus.uploading,
    'failed' => PendingPhotoStatus.failed,
    _ => PendingPhotoStatus.queued,
  };
}

/// Immutable domain model representing a locally persisted photo awaiting server upload.
@immutable
class PendingPhotoUploadItem {
  const PendingPhotoUploadItem({
    required this.id,
    required this.localFilePath,
    required this.originalFilename,
    this.routeId,
    this.localRecordingId,
    this.lon,
    this.lat,
    required this.tzOffsetMinutes,
    this.takenAt,
    required this.status,
    required this.attempts,
    this.nextRetryAt,
    this.lastError,
    required this.createdAt,
    this.uploadProgress,
  });

  final String id;
  final String localFilePath;
  final String originalFilename;
  final String? routeId;
  final String? localRecordingId;
  final double? lon;
  final double? lat;
  final int tzOffsetMinutes;
  final String? takenAt;
  final PendingPhotoStatus status;
  final int attempts;
  final DateTime? nextRetryAt;
  final String? lastError;
  final DateTime createdAt;
  final double? uploadProgress;

  bool get isWaitingForRoute =>
      (routeId == null || routeId!.isEmpty) &&
      localRecordingId != null &&
      localRecordingId!.isNotEmpty;

  GeoCoord? get coord =>
      lon != null && lat != null ? GeoCoord(lon: lon!, lat: lat!) : null;
}

/// Unified photo pin projected on MapLibre (server photo or local offline field photo).
@immutable
class MapPhotoPin {
  const MapPhotoPin({
    required this.id,
    required this.coord,
    this.routePhoto,
    this.pendingUpload,
  });

  final String id;
  final GeoCoord coord;
  final RoutePhoto? routePhoto;
  final PendingPhotoUploadItem? pendingUpload;

  bool get isLocalPending => pendingUpload != null;
}

/// Formats an ISO-8601 photo timestamp in local Polish `DD.MM.YYYY HH:MM`.
String? formatPhotoDateTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(iso.trim());
  if (parsed == null) return iso;
  final local = parsed.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final y = local.year.toString().padLeft(4, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$d.$m.$y $hh:$mm';
}

/// Formats file size cleanly in B / KB / MB.
String formatPhotoBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Polish pluralization for photo counts (`1 zdjęcie`, `2 zdjęcia`, `5 zdjęć`).
String formatPhotoCountPolish(int count) {
  final n = count < 0 ? 0 : count;
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (n == 1) return '1 zdjęcie';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return '$n zdjęcia';
  }
  return '$n zdjęć';
}
