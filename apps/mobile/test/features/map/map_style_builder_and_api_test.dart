import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:ridge_mobile/features/map/api/places_api.dart';
import 'package:ridge_mobile/features/map/api/tiles_api.dart';
import 'package:ridge_mobile/features/map/model/map_models.dart';
import 'package:ridge_mobile/features/map/model/map_style_builder.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/geo/trail_colors.dart';
import 'package:ridge_mobile/shared/platform/location_adapter.dart';
import 'package:ridge_mobile/shared/platform/map_network_auth.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object payload, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    status,
    headers: const {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

const _sampleBasemap = BasemapProvider(
  id: 'freemap',
  name: 'Freemap Outdoor',
  group: 'Mapy topograficzne',
  kind: BasemapKind.raster,
  url: 'https://outdoor.tiles.freemap.sk/{z}/{x}/{y}@2x?lang=pl',
  tileSize: 256,
  maxZoom: 16,
  attribution: '© Freemap Slovakia',
  enabled: true,
);

void main() {
  group('TrailColors & MapStyleBuilder', () {
    test(
      'TrailColors matches apps/web PTTK hex colors and offset expression',
      () {
        expect(TrailColors.hexForColor('red'), '#d62828');
        expect(TrailColors.hexForColor('blue'), '#1d4ed8');
        expect(TrailColors.hexForColor('green'), '#15803d');
        expect(TrailColors.hexForColor('yellow'), '#eab308');
        expect(TrailColors.hexForColor('black'), '#1f2937');
        expect(TrailColors.hexForColor('unknown'), '#ff7b00');
        expect(TrailColors.colorMatchExpression.first, 'match');
        expect(TrailColors.lineOffsetExpression.last, 3.5);
      },
    );

    test(
      'buildProxiedTileUrl encodes query/path while keeping literal {z}/{x}/{y} placeholders',
      () {
        final proxied = MapStyleBuilder.buildProxiedTileUrl(
          serverUrl: 'https://ridge.example.com/api/',
          upstreamTemplate: _sampleBasemap.url,
        );
        expect(
          proxied,
          'https://ridge.example.com/api/tiles?url='
          'https%3A%2F%2Foutdoor.tiles.freemap.sk%2F{z}%2F{x}%2F{y}%402x%3Flang%3Dpl',
        );
      },
    );

    test(
      'buildStyleJson wires raster basemap + vector trails with casing and offsets',
      () {
        final raw = MapStyleBuilder.buildStyleJson(
          serverUrl: 'https://ridge.example.com/api',
          basemap: _sampleBasemap,
          showVectorTrails: true,
          trailsTilesUrl: '/tiles/trails/{z}/{x}/{y}.pbf',
          isDarkTheme: true,
        );
        final doc = jsonDecode(raw) as Map<String, dynamic>;
        expect(doc['version'], 8);

        final sources = doc['sources'] as Map<String, dynamic>;
        expect(sources.containsKey(MapStyleBuilder.basemapSourceId), isTrue);
        expect(sources.containsKey(MapStyleBuilder.trailsSourceId), isTrue);

        final basemapSrc =
            sources[MapStyleBuilder.basemapSourceId] as Map<String, dynamic>;
        expect(basemapSrc['type'], 'raster');
        expect(basemapSrc['tileSize'], 256);
        expect(basemapSrc['maxzoom'], 16);

        final trailsSrc =
            sources[MapStyleBuilder.trailsSourceId] as Map<String, dynamic>;
        expect(trailsSrc['type'], 'vector');
        expect(trailsSrc['minzoom'], 4);
        expect(trailsSrc['maxzoom'], 14);
        expect(trailsSrc['tiles'], [
          'https://ridge.example.com/api/tiles/trails/{z}/{x}/{y}.pbf',
        ]);

        final layers = (doc['layers'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        final layerIds = layers.map((l) => l['id']).toList();
        expect(layerIds, [
          'ridge-background',
          MapStyleBuilder.basemapLayerId,
          MapStyleBuilder.trailsCasingLayerId,
          MapStyleBuilder.trailsLayerId,
        ]);

        final trailsLayer = layers.last;
        expect(trailsLayer['source-layer'], 'trails');
        final paint = trailsLayer['paint'] as Map<String, dynamic>;
        expect(paint['line-color'], TrailColors.colorMatchExpression);
        expect(paint['line-offset'], TrailColors.lineOffsetExpression);
      },
    );

    test('buildStyleJson omits vector trails when disabled or unavailable', () {
      final hidden =
          jsonDecode(
                MapStyleBuilder.buildStyleJson(
                  serverUrl: 'https://ridge.example.com/api',
                  basemap: _sampleBasemap,
                  showVectorTrails: false,
                  trailsTilesUrl: '/tiles/trails/{z}/{x}/{y}.pbf',
                  isDarkTheme: false,
                ),
              )
              as Map<String, dynamic>;
      expect(
        (hidden['sources'] as Map<String, dynamic>).containsKey(
          MapStyleBuilder.trailsSourceId,
        ),
        isFalse,
      );

      final missingArchive =
          jsonDecode(
                MapStyleBuilder.buildStyleJson(
                  serverUrl: 'https://ridge.example.com/api',
                  basemap: null,
                  showVectorTrails: true,
                  trailsTilesUrl: null,
                  isDarkTheme: false,
                ),
              )
              as Map<String, dynamic>;
      expect((missingArchive['sources'] as Map<String, dynamic>), isEmpty);
      final bgLayer =
          (missingArchive['layers'] as List<dynamic>).first
              as Map<String, dynamic>;
      expect(
        (bgLayer['paint'] as Map<String, dynamic>)['background-color'],
        '#f7f8fa',
      );
    });
  });

  group('MapLibreNetworkAuthSync & normalizeHeading', () {
    tearDown(MapLibreNetwork.reset);

    test('sets Bearer header scoped to server URL glob and clears cleanly', () {
      const sync = MapLibreNetworkAuthSync();
      sync.setCredentials(
        apiBaseUrl: 'https://ridge.example.com/api/',
        token: 'secret-token',
      );

      expect(
        MapLibreNetwork.headersFor(
          'https://ridge.example.com/api/tiles/trails/10/568/349.pbf',
          MapResourceKind.tile,
        ),
        {'Authorization': 'Bearer secret-token'},
      );
      expect(
        MapLibreNetwork.headersFor(
          'https://other.example.com/tiles/10/0/0.png',
          MapResourceKind.tile,
        ),
        isNull,
      );

      sync.clearCredentials();
      expect(MapLibreNetwork.requestHeaders, isEmpty);
    });

    test('normalizeHeading wraps negative and >360 angles and rejects NaN', () {
      expect(normalizeHeading(0), 0);
      expect(normalizeHeading(-45), 315);
      expect(normalizeHeading(450), 90);
      expect(normalizeHeading(double.nan), isNull);
      expect(normalizeHeading(null), isNull);
    });
  });

  group('TilesApi & PlacesApi DTO mapping', () {
    test('TilesApi parses providers and optional trails_tiles_url', () async {
      final dio = Dio();
      final adapter = _StubAdapter((_) {
        return _jsonResponse({
          'basemaps': [
            {
              'id': 'freemap',
              'name': 'Freemap',
              'group': 'Topo',
              'kind': 'raster',
              'url': 'https://outdoor.tiles.freemap.sk/{z}/{x}/{y}',
              'tile_size': 256,
              'max_zoom': 16,
              'attribution': '© Freemap',
              'enabled': true,
            },
            {
              'id': 'disabled-one',
              'name': 'Hidden',
              'group': 'Topo',
              'kind': 'raster',
              'url': 'https://example.com/{z}/{x}/{y}.png',
              'tile_size': 256,
              'max_zoom': 15,
              'attribution': '',
              'enabled': false,
            },
          ],
          'dem_url': 'https://dem.example/{z}/{x}/{y}.png',
          'hiking_overlay_url': 'https://hiking.example/{z}/{x}/{y}.png',
          'mtb_overlay_url': 'https://mtb.example/{z}/{x}/{y}.png',
          'trails_tiles_url': '/tiles/trails/{z}/{x}/{y}.pbf',
        });
      });
      dio.httpClientAdapter = adapter;

      final client = RidgeApiClient(
        readBaseUrl: () => 'https://ridge.example.com/api',
        readToken: () => 'tok',
        dio: dio,
      );
      final api = TilesApi(client);
      final config = await api.fetchMapConfig();

      expect(config.enabledBasemaps, hasLength(1));
      expect(config.enabledBasemaps.first.id, 'freemap');
      expect(config.trailsTilesUrl, '/tiles/trails/{z}/{x}/{y}.pbf');
      expect(adapter.requests.single.uri.path, '/api/tiles/providers');
    });

    test(
      'PlacesApi maps search results, recent places, record, and delete endpoints',
      () async {
        final dio = Dio();
        final adapter = _StubAdapter((options) {
          if (options.path.endsWith('/places/search')) {
            return _jsonResponse({
              'indexed': true,
              'items': [
                {
                  'id': 'node:123',
                  'name': 'Rysy',
                  'alt_name': 'Rysy (PL)',
                  'kind': 'peak',
                  'elevation_m': 2499,
                  'lon': 20.088,
                  'lat': 49.179,
                },
              ],
            });
          }
          if (options.path.endsWith('/places/recent') &&
              options.method == 'GET') {
            return _jsonResponse([
              {
                'id': 'node:456',
                'name': 'Schronisko Murowaniec',
                'kind': 'hut',
                'elevation_m': 1500,
                'lon': 20.006,
                'lat': 49.243,
              },
            ]);
          }
          return ResponseBody.fromString('', 204);
        });
        dio.httpClientAdapter = adapter;

        final client = RidgeApiClient(
          readBaseUrl: () => 'https://ridge.example.com/api',
          readToken: () => 'tok',
          dio: dio,
        );
        final api = PlacesApi(client);

        final search = await api.searchPlaces('Rysy', limit: 8);
        expect(search.indexed, isTrue);
        expect(search.items.single.name, 'Rysy');
        expect(search.items.single.polishKindLabel, 'Szczyt');
        expect(search.items.single.defaultFlyZoom, 15.5);

        final recent = await api.listRecentPlaces();
        expect(recent.single.name, 'Schronisko Murowaniec');
        expect(recent.single.defaultFlyZoom, 16.0);

        await api.recordRecentPlace(search.items.single);
        await api.deleteRecentPlace('node:123');
        await api.clearRecentPlaces();

        expect(
          adapter.requests.map((r) => '${r.method} ${r.uri.path}').toList(),
          [
            'GET /api/places/search',
            'GET /api/places/recent',
            'POST /api/places/recent',
            'DELETE /api/places/recent/node%3A123',
            'DELETE /api/places/recent',
          ],
        );
      },
    );

    test(
      'DTO parsers reject malformed payloads with InvalidResponseApiError',
      () {
        expect(
          () => MapConfigDto.fromJson(const <String, dynamic>{}),
          throwsA(isA<InvalidResponseApiError>()),
        );
        expect(
          () => PlaceResultDto.fromJson(const <String, dynamic>{'id': '1'}),
          throwsA(isA<InvalidResponseApiError>()),
        );
      },
    );
  });
}
