import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../model/photo_models.dart';

final photosApiProvider = Provider<PhotosApi>((ref) {
  return PhotosApi(ref.watch(apiClientProvider));
});

/// Explicit wire DTO for `RoutePhotoDto` from `apps/server/src/photos/dto.rs`.
class RoutePhotoDto {
  const RoutePhotoDto({
    required this.id,
    required this.routeId,
    required this.uploadedBy,
    required this.uploaderDisplayName,
    required this.originalFilename,
    required this.status,
    required this.processingError,
    required this.width,
    required this.height,
    required this.sizeBytes,
    required this.takenAt,
    required this.lon,
    required this.lat,
    required this.locationSource,
    required this.url,
    required this.thumbUrl,
    required this.originalUrl,
    required this.originalSizeBytes,
    required this.originalMime,
    required this.createdAt,
  });

  factory RoutePhotoDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final routeId = json['route_id'];
    if (id is! String || routeId is! String) {
      throw const InvalidResponseApiError(
        message: 'Invalid route photo payload',
      );
    }
    return RoutePhotoDto(
      id: id,
      routeId: routeId,
      uploadedBy: json['uploaded_by'] as String?,
      uploaderDisplayName: json['uploader_display_name'] as String? ?? '',
      originalFilename: json['original_filename'] as String? ?? '',
      status: json['status'] as String? ?? 'ready',
      processingError: json['processing_error'] as String?,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      takenAt: json['taken_at'] as String?,
      lon: (json['lon'] as num?)?.toDouble(),
      lat: (json['lat'] as num?)?.toDouble(),
      locationSource: json['location_source'] as String? ?? 'none',
      url: json['url'] as String?,
      thumbUrl: json['thumb_url'] as String?,
      originalUrl: json['original_url'] as String?,
      originalSizeBytes: (json['original_size_bytes'] as num?)?.toInt(),
      originalMime: json['original_mime'] as String?,
      createdAt: json['created_at'] as String? ?? '',
    );
  }

  final String id;
  final String routeId;
  final String? uploadedBy;
  final String uploaderDisplayName;
  final String originalFilename;
  final String status;
  final String? processingError;
  final int width;
  final int height;
  final int sizeBytes;
  final String? takenAt;
  final double? lon;
  final double? lat;
  final String locationSource;
  final String? url;
  final String? thumbUrl;
  final String? originalUrl;
  final int? originalSizeBytes;
  final String? originalMime;
  final String createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'route_id': routeId,
    'uploaded_by': uploadedBy,
    'uploader_display_name': uploaderDisplayName,
    'original_filename': originalFilename,
    'status': status,
    'processing_error': processingError,
    'width': width,
    'height': height,
    'size_bytes': sizeBytes,
    'taken_at': takenAt,
    'lon': lon,
    'lat': lat,
    'location_source': locationSource,
    'url': url,
    'thumb_url': thumbUrl,
    'original_url': originalUrl,
    'original_size_bytes': originalSizeBytes,
    'original_mime': originalMime,
    'created_at': createdAt,
  };

  RoutePhoto toDomain({String? Function(String path)? resolveUrl}) {
    String? resolve(String? raw) {
      if (raw == null || raw.isEmpty) return null;
      return resolveUrl != null ? resolveUrl(raw) : raw;
    }

    return RoutePhoto(
      id: id,
      routeId: routeId,
      uploadedBy: uploadedBy,
      uploaderDisplayName: uploaderDisplayName,
      originalFilename: originalFilename,
      status: parsePhotoStatus(status),
      processingError: processingError,
      width: width,
      height: height,
      sizeBytes: sizeBytes,
      takenAt: takenAt,
      lon: lon,
      lat: lat,
      locationSource: parsePhotoLocationSource(locationSource),
      url: resolve(url),
      thumbUrl: resolve(thumbUrl),
      originalUrl: resolve(originalUrl),
      originalSizeBytes: originalSizeBytes,
      originalMime: originalMime,
      createdAt: createdAt,
    );
  }
}

/// Encodes a [RoutePhoto] into compact JSON for offline Drift caching.
String encodeRoutePhotoCache(RoutePhoto photo) {
  return jsonEncode(<String, Object?>{
    'id': photo.id,
    'route_id': photo.routeId,
    'uploaded_by': photo.uploadedBy,
    'uploader_display_name': photo.uploaderDisplayName,
    'original_filename': photo.originalFilename,
    'status': serializePhotoStatus(photo.status),
    'processing_error': photo.processingError,
    'width': photo.width,
    'height': photo.height,
    'size_bytes': photo.sizeBytes,
    'taken_at': photo.takenAt,
    'lon': photo.lon,
    'lat': photo.lat,
    'location_source': serializePhotoLocationSource(photo.locationSource),
    'url': photo.url,
    'thumb_url': photo.thumbUrl,
    'original_url': photo.originalUrl,
    'original_size_bytes': photo.originalSizeBytes,
    'original_mime': photo.originalMime,
    'created_at': photo.createdAt,
  });
}

/// Decodes a cached photo JSON payload safely.
RoutePhoto? tryDecodeRoutePhotoCache(
  String rawJson, {
  String? Function(String path)? resolveUrl,
}) {
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return null;
    return RoutePhotoDto.fromJson(decoded).toDomain(resolveUrl: resolveUrl);
  } catch (_) {
    return null;
  }
}

/// API client for route photos (`GET/POST/PATCH/DELETE /routes/{id}/photos` & GPX matching).
class PhotosApi {
  const PhotosApi(this._client);

  final RidgeApiClient _client;

  Map<String, String> buildImageHeaders() => _client.buildAuthHeaders();

  String? resolveUrl(String path) => _client.resolveUrlOrNull(path);

  RoutePhoto? mapPhotoFromEventPayload(Map<String, dynamic>? payload) {
    if (payload == null) return null;
    try {
      return RoutePhotoDto.fromJson(
        payload,
      ).toDomain(resolveUrl: _client.resolveUrlOrNull);
    } catch (_) {
      return null;
    }
  }

  Future<List<RoutePhoto>> fetchRoutePhotos(String routeId) async {
    final encoded = Uri.encodeComponent(routeId);
    final raw = await _client.getJsonList('/routes/$encoded/photos');
    final out = <RoutePhoto>[];
    for (final entry in raw) {
      final map = entry is Map<String, dynamic>
          ? entry
          : entry is Map<Object?, Object?>
          ? Map<String, dynamic>.from(entry)
          : null;
      if (map != null) {
        out.add(
          RoutePhotoDto.fromJson(
            map,
          ).toDomain(resolveUrl: _client.resolveUrlOrNull),
        );
      }
    }
    return out;
  }

  Future<RoutePhoto> uploadRoutePhoto({
    required String routeId,
    required String filePath,
    required String filename,
    required int tzOffsetMinutes,
    double? lon,
    double? lat,
    String? takenAt,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    final encoded = Uri.encodeComponent(routeId);
    final fields = <String, Object?>{
      'file': await MultipartFile.fromFile(filePath, filename: filename),
      'tz_offset_minutes': tzOffsetMinutes.toString(),
      if (lon != null && lat != null) 'lon': lon.toString(),
      if (lon != null && lat != null) 'lat': lat.toString(),
      if (takenAt != null && takenAt.isNotEmpty) 'taken_at': takenAt,
    };
    final json = await _client.postMultipart(
      '/routes/$encoded/photos',
      formData: FormData.fromMap(fields),
      onSendProgress: onSendProgress,
      cancelToken: cancelToken,
    );
    return RoutePhotoDto.fromJson(
      json,
    ).toDomain(resolveUrl: _client.resolveUrlOrNull);
  }

  Future<RoutePhoto> updateRoutePhoto(
    String routeId,
    String photoId, {
    double? lon,
    double? lat,
    bool clearLocation = false,
  }) async {
    final rId = Uri.encodeComponent(routeId);
    final pId = Uri.encodeComponent(photoId);
    final json = await _client.patchJson(
      '/routes/$rId/photos/$pId',
      body: <String, Object?>{
        'lon': ?lon,
        'lat': ?lat,
        'clear_location': clearLocation,
      },
    );
    return RoutePhotoDto.fromJson(
      json,
    ).toDomain(resolveUrl: _client.resolveUrlOrNull);
  }

  Future<void> deleteRoutePhoto(String routeId, String photoId) {
    final rId = Uri.encodeComponent(routeId);
    final pId = Uri.encodeComponent(photoId);
    return _client.deleteNoContent('/routes/$rId/photos/$pId');
  }

  Future<MatchPhotosResult> matchRoutePhotos(
    String routeId, {
    int? timeOffsetSecs,
    bool overwriteGpxMatches = false,
  }) async {
    final rId = Uri.encodeComponent(routeId);
    final json = await _client.postJson(
      '/routes/$rId/photos/match-gpx',
      body: <String, Object?>{
        if (timeOffsetSecs != null && timeOffsetSecs != 0)
          'time_offset_secs': timeOffsetSecs,
        'overwrite_gpx_matches': overwriteGpxMatches,
      },
    );
    final matchedCount = (json['matched_count'] as num?)?.toInt() ?? 0;
    final rawPhotos = json['photos'];
    final photos = <RoutePhoto>[];
    if (rawPhotos is List<dynamic>) {
      for (final item in rawPhotos) {
        final map = item is Map<String, dynamic>
            ? item
            : item is Map<Object?, Object?>
            ? Map<String, dynamic>.from(item)
            : null;
        if (map != null) {
          photos.add(
            RoutePhotoDto.fromJson(
              map,
            ).toDomain(resolveUrl: _client.resolveUrlOrNull),
          );
        }
      }
    }
    return MatchPhotosResult(matchedCount: matchedCount, photos: photos);
  }
}
