import 'package:flutter/foundation.dart';

import '../../../shared/geo/corridor_builder.dart';

/// Lifecycle status of a per-route offline corridor pack.
enum OfflinePackStatus {
  downloading('Pobieranie'),
  ready('Gotowy'),
  partial('Częściowy'),
  failed('Błąd');

  const OfflinePackStatus(this.polishLabel);

  final String polishLabel;

  String get wireValue => name;
}

OfflinePackStatus parseOfflinePackStatus(String? raw) {
  return switch (raw) {
    'downloading' => OfflinePackStatus.downloading,
    'ready' => OfflinePackStatus.ready,
    'partial' => OfflinePackStatus.partial,
    _ => OfflinePackStatus.failed,
  };
}

/// Persisted metadata for a downloaded (or partially downloaded) route corridor pack.
@immutable
class OfflinePackRecord {
  const OfflinePackRecord({
    required this.id,
    required this.routeId,
    required this.name,
    required this.basemapId,
    required this.basemapName,
    required this.status,
    required this.sizeBytes,
    required this.minZoom,
    required this.maxZoom,
    required this.tileCount,
    required this.regionIds,
    required this.boxes,
    this.downloadedAt,
    this.errorMessage,
    required this.updatedAt,
  });

  final String id;
  final String? routeId;
  final String name;
  final String basemapId;
  final String basemapName;
  final OfflinePackStatus status;
  final int sizeBytes;
  final int minZoom;
  final int maxZoom;
  final int tileCount;
  final List<int> regionIds;
  final List<CorridorBox> boxes;
  final DateTime? downloadedAt;
  final String? errorMessage;
  final DateTime updatedAt;

  bool get isReady => status == OfflinePackStatus.ready;
  bool get isDownloading => status == OfflinePackStatus.downloading;
  bool get canRetry =>
      status == OfflinePackStatus.partial || status == OfflinePackStatus.failed;

  String get formattedSize => formatBytesPolish(sizeBytes);
  String get zoomRangeLabel => 'z$minZoom\u2011z$maxZoom';
  String get effectiveBasemapLabel =>
      basemapName.trim().isNotEmpty ? basemapName : basemapId;
}

/// Live in-memory progress snapshot emitted while a route pack is actively downloading.
@immutable
class OfflineDownloadProgressState {
  const OfflineDownloadProgressState({
    required this.packId,
    required this.routeId,
    required this.completedBoxes,
    required this.totalBoxes,
    required this.completedTiles,
    required this.estimatedTotalTiles,
    required this.downloadedBytes,
    required this.progress,
    this.isCancelling = false,
  });

  final String packId;
  final String routeId;
  final int completedBoxes;
  final int totalBoxes;
  final int completedTiles;
  final int estimatedTotalTiles;
  final int downloadedBytes;

  /// Normalized overall progress in `0.0..1.0`.
  final double progress;
  final bool isCancelling;

  int get percent => (progress * 100).round().clamp(0, 100);

  OfflineDownloadProgressState copyWith({bool? isCancelling}) =>
      OfflineDownloadProgressState(
        packId: packId,
        routeId: routeId,
        completedBoxes: completedBoxes,
        totalBoxes: totalBoxes,
        completedTiles: completedTiles,
        estimatedTotalTiles: estimatedTotalTiles,
        downloadedBytes: downloadedBytes,
        progress: progress,
        isCancelling: isCancelling ?? this.isCancelling,
      );
}

/// Immutable state exposed by `OfflinePackManager`.
@immutable
class OfflinePacksState {
  const OfflinePacksState({
    this.packs = const <OfflinePackRecord>[],
    this.activeDownloads = const <String, OfflineDownloadProgressState>{},
    this.isLoading = true,
    this.isClearingCache = false,
    this.noticeMessage,
  });

  final List<OfflinePackRecord> packs;

  /// Active downloads keyed by `routeId`.
  final Map<String, OfflineDownloadProgressState> activeDownloads;
  final bool isLoading;
  final bool isClearingCache;
  final String? noticeMessage;

  int get totalBytes => packs.fold<int>(0, (sum, p) => sum + p.sizeBytes);

  int get readyCount => packs.where((p) => p.isReady).length;

  String get formattedTotalSize => formatBytesPolish(totalBytes);

  OfflinePackRecord? packForRoute(String routeId) {
    for (final pack in packs) {
      if (pack.routeId == routeId) return pack;
    }
    return null;
  }

  OfflineDownloadProgressState? activeDownloadForRoute(String routeId) =>
      activeDownloads[routeId];

  Map<String, int> get readyPackSizesByRouteId {
    final map = <String, int>{};
    for (final p in packs) {
      if (p.isReady && p.routeId != null) {
        map[p.routeId!] = p.sizeBytes;
      }
    }
    return map;
  }

  OfflinePacksState copyWith({
    List<OfflinePackRecord>? packs,
    Map<String, OfflineDownloadProgressState>? activeDownloads,
    bool? isLoading,
    bool? isClearingCache,
    String? noticeMessage,
    bool clearNotice = false,
  }) {
    return OfflinePacksState(
      packs: packs ?? this.packs,
      activeDownloads: activeDownloads ?? this.activeDownloads,
      isLoading: isLoading ?? this.isLoading,
      isClearingCache: isClearingCache ?? this.isClearingCache,
      noticeMessage: clearNotice ? null : (noticeMessage ?? this.noticeMessage),
    );
  }
}

/// Formats byte counts cleanly for Polish Alpine Instrument telemetry with non-breaking spaces.
String formatBytesPolish(int bytes) {
  if (bytes <= 0) return '0\u00A0B';
  if (bytes < 1024) return '$bytes\u00A0B';
  final kb = bytes / 1024.0;
  if (kb < 1024.0) return '${kb.round()}\u00A0KB';
  final mb = kb / 1024.0;
  if (mb < 1024.0) {
    return mb >= 100
        ? '${mb.round()}\u00A0MB'
        : '${mb.toStringAsFixed(1)}\u00A0MB';
  }
  final gb = mb / 1024.0;
  return '${gb.toStringAsFixed(2)}\u00A0GB';
}

/// Formats a UTC/local download date as `DD.MM.YYYY`.
String formatPackDatePolish(DateTime dt) {
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  return '$d.$m.${local.year}';
}
