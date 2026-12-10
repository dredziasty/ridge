import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Connection lifecycle states exposed by `RealtimeClient`.
enum RealtimeConnectionState { disconnected, connecting, connected, revoked }

/// Typed realtime event parsed from an authenticated `GET /ws` JSON frame.
@immutable
sealed class RealtimeEvent {
  const RealtimeEvent();
}

final class RealtimePongEvent extends RealtimeEvent {
  const RealtimePongEvent();
}

final class RealtimeResyncEvent extends RealtimeEvent {
  const RealtimeResyncEvent();
}

final class RealtimeSessionRevokedEvent extends RealtimeEvent {
  const RealtimeSessionRevokedEvent({required this.reason});

  final String reason;
}

final class RealtimeRouteChangedEvent extends RealtimeEvent {
  const RealtimeRouteChangedEvent({
    required this.routeId,
    required this.kind,
    required this.actorUserId,
  });

  final String routeId;
  final String kind;
  final String actorUserId;
}

final class RealtimeRouteRemovedEvent extends RealtimeEvent {
  const RealtimeRouteRemovedEvent({
    required this.routeId,
    required this.reason,
    required this.actorUserId,
  });

  final String routeId;
  final String reason;
  final String actorUserId;
}

final class RealtimeMapConfigChangedEvent extends RealtimeEvent {
  const RealtimeMapConfigChangedEvent();
}

final class RealtimeUserMapSettingsChangedEvent extends RealtimeEvent {
  const RealtimeUserMapSettingsChangedEvent();
}

final class RealtimeRecentPlacesChangedEvent extends RealtimeEvent {
  const RealtimeRecentPlacesChangedEvent();
}

final class RealtimePhotoCreatedEvent extends RealtimeEvent {
  const RealtimePhotoCreatedEvent({required this.routeId, this.photoPayload});

  final String routeId;
  final Map<String, dynamic>? photoPayload;
}

final class RealtimePhotoReadyEvent extends RealtimeEvent {
  const RealtimePhotoReadyEvent({required this.routeId, this.photoPayload});

  final String routeId;
  final Map<String, dynamic>? photoPayload;
}

final class RealtimePhotoUpdatedEvent extends RealtimeEvent {
  const RealtimePhotoUpdatedEvent({required this.routeId, this.photoPayload});

  final String routeId;
  final Map<String, dynamic>? photoPayload;
}

final class RealtimePhotoFailedEvent extends RealtimeEvent {
  const RealtimePhotoFailedEvent({
    required this.routeId,
    required this.photoId,
    required this.error,
  });

  final String routeId;
  final String photoId;
  final String error;
}

final class RealtimePhotoDeletedEvent extends RealtimeEvent {
  const RealtimePhotoDeletedEvent({
    required this.routeId,
    required this.photoId,
  });

  final String routeId;
  final String photoId;
}

final class RealtimePhotosMatchedEvent extends RealtimeEvent {
  const RealtimePhotosMatchedEvent({
    required this.routeId,
    required this.matchedCount,
  });

  final String routeId;
  final int matchedCount;
}

final class RealtimeMobileReleasesChangedEvent extends RealtimeEvent {
  const RealtimeMobileReleasesChangedEvent();
}

final class RealtimeUnknownEvent extends RealtimeEvent {
  const RealtimeUnknownEvent(this.type);

  final String type;
}

/// Parses a UTF-8 WebSocket JSON frame into a typed [RealtimeEvent], or null if invalid.
RealtimeEvent? parseRealtimeEvent(String rawFrame) {
  final Object? decoded;
  try {
    decoded = jsonDecode(rawFrame);
  } catch (_) {
    return null;
  }
  if (decoded is! Map<String, dynamic>) {
    return null;
  }
  final type = decoded['type'];
  if (type is! String || type.isEmpty) {
    return null;
  }

  return switch (type) {
    'pong' => const RealtimePongEvent(),
    'resync' => const RealtimeResyncEvent(),
    'session_revoked' => RealtimeSessionRevokedEvent(
      reason: decoded['reason'] as String? ?? 'revoked',
    ),
    'route_changed' => RealtimeRouteChangedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      kind: decoded['kind'] as String? ?? 'meta',
      actorUserId: decoded['actor_user_id'] as String? ?? '',
    ),
    'route_removed' => RealtimeRouteRemovedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      reason: decoded['reason'] as String? ?? 'deleted',
      actorUserId: decoded['actor_user_id'] as String? ?? '',
    ),
    'map_config_changed' => const RealtimeMapConfigChangedEvent(),
    'user_map_settings_changed' => const RealtimeUserMapSettingsChangedEvent(),
    'recent_places_changed' => const RealtimeRecentPlacesChangedEvent(),
    'photo_created' => RealtimePhotoCreatedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      photoPayload: _asMapOrNull(decoded['photo']),
    ),
    'photo_ready' => RealtimePhotoReadyEvent(
      routeId: decoded['route_id'] as String? ?? '',
      photoPayload: _asMapOrNull(decoded['photo']),
    ),
    'photo_updated' => RealtimePhotoUpdatedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      photoPayload: _asMapOrNull(decoded['photo']),
    ),
    'photo_failed' => RealtimePhotoFailedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      photoId: decoded['photo_id'] as String? ?? '',
      error: decoded['error'] as String? ?? '',
    ),
    'photo_deleted' => RealtimePhotoDeletedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      photoId: decoded['photo_id'] as String? ?? '',
    ),
    'photos_matched' => RealtimePhotosMatchedEvent(
      routeId: decoded['route_id'] as String? ?? '',
      matchedCount: (decoded['matched_count'] as num?)?.toInt() ?? 0,
    ),
    'mobile_releases_changed' => const RealtimeMobileReleasesChangedEvent(),
    _ => RealtimeUnknownEvent(type),
  };
}

Map<String, dynamic>? _asMapOrNull(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map<Object?, Object?>) return Map<String, dynamic>.from(raw);
  return null;
}
