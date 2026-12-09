import 'dart:convert';

import '../../../shared/geo/trail_colors.dart';
import 'map_models.dart';

/// Builds local MapLibre Style Spec v8 JSON documents combining the active
/// server-proxied raster basemap with authenticated vector hiking trails.
abstract final class MapStyleBuilder {
  static const String basemapSourceId = 'ridge-basemap';
  static const String basemapLayerId = 'ridge-basemap-layer';
  static const String trailsSourceId = 'ridge-trails-vector';
  static const String trailsCasingLayerId = 'ridge-trails-vector-casing';
  static const String trailsLayerId = 'ridge-trails-vector-layer';

  /// Encodes an upstream tile URL template for `GET /tiles?url=...` while
  /// preserving literal MapLibre substitution tokens (`{z}`, `{x}`, `{y}`, `{-y}`, `{ratio}`).
  static String buildProxiedTileUrl({
    required String serverUrl,
    required String upstreamTemplate,
  }) {
    final base = _stripTrailingSlash(serverUrl);
    final encoded = Uri.encodeQueryComponent(upstreamTemplate)
        .replaceAll('%7Bz%7D', '{z}')
        .replaceAll('%7Bx%7D', '{x}')
        .replaceAll('%7By%7D', '{y}')
        .replaceAll('%7B-y%7D', '{-y}')
        .replaceAll('%7Bratio%7D', '{ratio}');
    return '$base/tiles?url=$encoded';
  }

  /// Resolves a relative server tile path (e.g. `/tiles/trails/{z}/{x}/{y}.pbf`)
  /// against [serverUrl], or returns an absolute URL untouched.
  static String resolveServerTileUrl({
    required String serverUrl,
    required String pathOrUrl,
  }) {
    final trimmed = pathOrUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final base = _stripTrailingSlash(serverUrl);
    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$base$normalizedPath';
  }

  /// Builds a MapLibre v8 style document as a JSON string.
  ///
  /// When [basemap] is null (for example during initial load or offline start before
  /// the first `/tiles/providers` fetch), returns a minimal themed background style
  /// so MapLibre never fetches unauthenticated third-party demo tiles.
  static String buildStyleJson({
    required String? serverUrl,
    required BasemapProvider? basemap,
    required bool showVectorTrails,
    String? trailsTilesUrl,
    bool isDarkTheme = true,
  }) {
    final bgColor = isDarkTheme ? '#0d1014' : '#f7f8fa';
    final sources = <String, Object?>{};
    final layers = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'ridge-background',
        'type': 'background',
        'paint': <String, Object?>{'background-color': bgColor},
      },
    ];

    final hasServer = serverUrl != null && serverUrl.trim().isNotEmpty;

    if (hasServer && basemap != null && basemap.kind == BasemapKind.raster) {
      final tileUrl = buildProxiedTileUrl(
        serverUrl: serverUrl,
        upstreamTemplate: basemap.url,
      );
      sources[basemapSourceId] = <String, Object?>{
        'type': 'raster',
        'tiles': <String>[tileUrl],
        'tileSize': basemap.tileSize > 0 ? basemap.tileSize : 256,
        'maxzoom': basemap.maxZoom.clamp(1, 22),
        if (basemap.attribution.isNotEmpty) 'attribution': basemap.attribution,
      };
      layers.add(<String, Object?>{
        'id': basemapLayerId,
        'type': 'raster',
        'source': basemapSourceId,
      });
    }

    if (hasServer &&
        showVectorTrails &&
        trailsTilesUrl != null &&
        trailsTilesUrl.trim().isNotEmpty) {
      final resolvedTrailsUrl = resolveServerTileUrl(
        serverUrl: serverUrl,
        pathOrUrl: trailsTilesUrl,
      );
      sources[trailsSourceId] = <String, Object?>{
        'type': 'vector',
        'tiles': <String>[resolvedTrailsUrl],
        'minzoom': TrailColors.minZoom,
        'maxzoom': TrailColors.maxZoom,
      };

      // High-contrast casing keeps yellow and dark-black PTTK trails readable
      // over dense topographic contour lines in bright mountain sunlight.
      layers.add(<String, Object?>{
        'id': trailsCasingLayerId,
        'type': 'line',
        'source': trailsSourceId,
        'source-layer': TrailColors.sourceLayer,
        'layout': <String, Object?>{'line-join': 'round', 'line-cap': 'round'},
        'paint': <String, Object?>{
          'line-color': isDarkTheme
              ? 'rgba(13, 16, 20, 0.72)'
              : 'rgba(255, 255, 255, 0.82)',
          'line-width': <Object>[
            'interpolate',
            <Object>['linear'],
            <Object>['zoom'],
            8,
            3.2,
            14,
            5.4,
          ],
          'line-offset': TrailColors.lineOffsetExpression,
        },
      });

      layers.add(<String, Object?>{
        'id': trailsLayerId,
        'type': 'line',
        'source': trailsSourceId,
        'source-layer': TrailColors.sourceLayer,
        'layout': <String, Object?>{'line-join': 'round', 'line-cap': 'round'},
        'paint': <String, Object?>{
          'line-color': TrailColors.colorMatchExpression,
          'line-width': <Object>[
            'interpolate',
            <Object>['linear'],
            <Object>['zoom'],
            8,
            2.0,
            14,
            3.2,
          ],
          'line-offset': TrailColors.lineOffsetExpression,
        },
      });
    }

    return jsonEncode(<String, Object?>{
      'version': 8,
      'sources': sources,
      'layers': layers,
    });
  }

  static String _stripTrailingSlash(String raw) {
    var s = raw.trim();
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }
}
