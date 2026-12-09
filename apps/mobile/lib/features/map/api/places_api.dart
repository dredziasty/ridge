import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../model/map_models.dart';

final placesApiProvider = Provider<PlacesApi>((ref) {
  return PlacesApi(ref.watch(apiClientProvider));
});

/// Explicit wire DTO for a mountain place (`PlaceDto`).
class PlaceResultDto {
  const PlaceResultDto({
    required this.id,
    required this.name,
    required this.altName,
    required this.kind,
    required this.elevationM,
    required this.lon,
    required this.lat,
  });

  factory PlaceResultDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final kind = json['kind'];
    final lon = json['lon'];
    final lat = json['lat'];
    if (id is! String ||
        name is! String ||
        kind is! String ||
        lon is! num ||
        lat is! num) {
      throw const InvalidResponseApiError(message: 'Invalid place payload');
    }
    return PlaceResultDto(
      id: id,
      name: name,
      altName: json['alt_name'] as String?,
      kind: kind,
      elevationM: (json['elevation_m'] as num?)?.round(),
      lon: lon.toDouble(),
      lat: lat.toDouble(),
    );
  }

  final String id;
  final String name;
  final String? altName;
  final String kind;
  final int? elevationM;
  final double lon;
  final double lat;

  PlaceResult toDomain() {
    return PlaceResult(
      id: id,
      name: name,
      altName: altName,
      kind: kind,
      elevationM: elevationM,
      lon: lon,
      lat: lat,
    );
  }

  static Map<String, Object?> toRecordPayload(PlaceResult place) {
    return <String, Object?>{
      'id': place.id,
      'name': place.name,
      if (place.altName != null) 'alt_name': place.altName,
      'kind': place.kind,
      'elevation_m': place.elevationM,
      'lon': place.lon,
      'lat': place.lat,
    };
  }
}

/// Explicit wire DTO for `GET /places/search`.
class PlaceSearchResponseDto {
  const PlaceSearchResponseDto({required this.items, required this.indexed});

  factory PlaceSearchResponseDto.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List<dynamic>) {
      throw const InvalidResponseApiError(
        message: 'Missing items array in place search response',
      );
    }
    final items = <PlaceResultDto>[];
    for (final entry in rawItems) {
      if (entry is Map<String, dynamic>) {
        items.add(PlaceResultDto.fromJson(entry));
      } else if (entry is Map<Object?, Object?>) {
        items.add(PlaceResultDto.fromJson(Map<String, dynamic>.from(entry)));
      }
    }
    return PlaceSearchResponseDto(
      items: items,
      indexed: json['indexed'] as bool? ?? true,
    );
  }

  final List<PlaceResultDto> items;
  final bool indexed;

  PlaceSearchResult toDomain() {
    return PlaceSearchResult(
      items: items.map((e) => e.toDomain()).toList(growable: false),
      indexed: indexed,
    );
  }
}

/// API client for mountain place search and per-user recent search history.
class PlacesApi {
  const PlacesApi(this._client);

  final RidgeApiClient _client;

  Future<PlaceSearchResult> searchPlaces(String query, {int limit = 10}) async {
    final json = await _client.getJson(
      '/places/search',
      queryParameters: <String, Object?>{'q': query, 'limit': limit},
    );
    return PlaceSearchResponseDto.fromJson(json).toDomain();
  }

  Future<List<PlaceResult>> listRecentPlaces() async {
    final rawList = await _client.getJsonList('/places/recent');
    final results = <PlaceResult>[];
    for (final entry in rawList) {
      if (entry is Map<String, dynamic>) {
        results.add(PlaceResultDto.fromJson(entry).toDomain());
      } else if (entry is Map<Object?, Object?>) {
        results.add(
          PlaceResultDto.fromJson(Map<String, dynamic>.from(entry)).toDomain(),
        );
      }
    }
    return results;
  }

  Future<void> recordRecentPlace(PlaceResult place) {
    return _client.postNoContent(
      '/places/recent',
      body: PlaceResultDto.toRecordPayload(place),
    );
  }

  Future<void> deleteRecentPlace(String placeId) {
    final encoded = Uri.encodeComponent(placeId);
    return _client.deleteNoContent('/places/recent/$encoded');
  }

  Future<void> clearRecentPlaces() {
    return _client.deleteNoContent('/places/recent');
  }
}
