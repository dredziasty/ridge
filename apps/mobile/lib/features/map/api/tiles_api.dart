import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../model/map_models.dart';

final tilesApiProvider = Provider<TilesApi>((ref) {
  return TilesApi(ref.watch(apiClientProvider));
});

/// Explicit wire DTO for `BasemapProvider` from `GET /tiles/providers`.
class BasemapProviderDto {
  const BasemapProviderDto({
    required this.id,
    required this.name,
    required this.group,
    required this.kind,
    required this.url,
    required this.tileSize,
    required this.maxZoom,
    required this.attribution,
    required this.enabled,
  });

  factory BasemapProviderDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final url = json['url'];
    if (id is! String || name is! String || url is! String) {
      throw const InvalidResponseApiError(
        message: 'Invalid basemap provider payload',
      );
    }
    return BasemapProviderDto(
      id: id,
      name: name,
      group: json['group'] as String? ?? 'Inne',
      kind: json['kind'] as String? ?? 'raster',
      url: url,
      tileSize: (json['tile_size'] as num?)?.toInt() ?? 256,
      maxZoom: (json['max_zoom'] as num?)?.toInt() ?? 18,
      attribution: json['attribution'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? true,
    );
  }

  final String id;
  final String name;
  final String group;
  final String kind;
  final String url;
  final int tileSize;
  final int maxZoom;
  final String attribution;
  final bool enabled;

  BasemapProvider toDomain() {
    return BasemapProvider(
      id: id,
      name: name,
      group: group,
      kind: kind == 'vector' ? BasemapKind.vector : BasemapKind.raster,
      url: url,
      tileSize: tileSize,
      maxZoom: maxZoom,
      attribution: attribution,
      enabled: enabled,
    );
  }
}

/// Explicit wire DTO for `MapConfig` from `GET /tiles/providers`.
class MapConfigDto {
  const MapConfigDto({
    required this.basemaps,
    required this.demUrl,
    required this.hikingOverlayUrl,
    required this.mtbOverlayUrl,
    required this.trailsTilesUrl,
  });

  factory MapConfigDto.fromJson(Map<String, dynamic> json) {
    final rawBasemaps = json['basemaps'];
    if (rawBasemaps is! List<dynamic>) {
      throw const InvalidResponseApiError(
        message: 'Missing basemaps array in map config',
      );
    }
    final basemaps = <BasemapProviderDto>[];
    for (final entry in rawBasemaps) {
      if (entry is Map<String, dynamic>) {
        basemaps.add(BasemapProviderDto.fromJson(entry));
      } else if (entry is Map<Object?, Object?>) {
        basemaps.add(
          BasemapProviderDto.fromJson(Map<String, dynamic>.from(entry)),
        );
      }
    }
    return MapConfigDto(
      basemaps: basemaps,
      demUrl: json['dem_url'] as String? ?? '',
      hikingOverlayUrl: json['hiking_overlay_url'] as String? ?? '',
      mtbOverlayUrl: json['mtb_overlay_url'] as String? ?? '',
      trailsTilesUrl: json['trails_tiles_url'] as String?,
    );
  }

  final List<BasemapProviderDto> basemaps;
  final String demUrl;
  final String hikingOverlayUrl;
  final String mtbOverlayUrl;
  final String? trailsTilesUrl;

  MapConfig toDomain() {
    return MapConfig(
      basemaps: basemaps.map((e) => e.toDomain()).toList(growable: false),
      demUrl: demUrl,
      hikingOverlayUrl: hikingOverlayUrl,
      mtbOverlayUrl: mtbOverlayUrl,
      trailsTilesUrl: trailsTilesUrl,
    );
  }
}

/// API client for basemap providers and vector trail configuration.
class TilesApi {
  const TilesApi(this._client);

  final RidgeApiClient _client;

  Future<MapConfig> fetchMapConfig() async {
    final json = await _client.getJson('/tiles/providers');
    return MapConfigDto.fromJson(json).toDomain();
  }
}

/// Serializes [MapConfig] to JSON for local Drift `cached_map_config` persistence.
String encodeMapConfigCache(MapConfig config) {
  return jsonEncode(<String, Object?>{
    'basemaps': config.basemaps
        .map(
          (b) => <String, Object?>{
            'id': b.id,
            'name': b.name,
            'group': b.group,
            'kind': b.kind == BasemapKind.vector ? 'vector' : 'raster',
            'url': b.url,
            'tile_size': b.tileSize,
            'max_zoom': b.maxZoom,
            'attribution': b.attribution,
            'enabled': b.enabled,
          },
        )
        .toList(growable: false),
    'dem_url': config.demUrl,
    'hiking_overlay_url': config.hikingOverlayUrl,
    'mtb_overlay_url': config.mtbOverlayUrl,
    if (config.trailsTilesUrl != null)
      'trails_tiles_url': config.trailsTilesUrl,
  });
}

/// Attempts to decode cached `MapConfig` JSON from Drift SQLite.
MapConfig? tryDecodeMapConfigCache(String? rawJson) {
  if (rawJson == null || rawJson.isEmpty) return null;
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is Map<String, dynamic>) {
      return MapConfigDto.fromJson(decoded).toDomain();
    }
    return null;
  } catch (_) {
    return null;
  }
}
