import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/api/api_client.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';
import 'routes_dtos.dart';

export 'routes_dtos.dart';

final routesApiProvider = Provider<RoutesApi>((ref) {
  return RoutesApi(ref.watch(apiClientProvider));
});

/// API client for saved/shared routes, metadata, sharing, and peer directory.
class RoutesApi {
  const RoutesApi(this._client);

  final RidgeApiClient _client;

  Future<List<RouteSummary>> fetchRoutes() async {
    final rawList = await _client.getJsonList('/routes');
    return _mapList(rawList, (m) => RouteSummaryDto.fromJson(m).toDomain());
  }

  Future<Map<String, int>> fetchPhotoCounts() async {
    final rawList = await _client.getJsonList('/routes/photo-counts');
    final counts = <String, int>{};
    for (final entry in _asMaps(rawList)) {
      final dto = RoutePhotoCountDto.fromJson(entry);
      counts[dto.routeId] = dto.count;
    }
    return counts;
  }

  Future<SavedRoute> fetchRouteDetail(String routeId) async {
    final encoded = Uri.encodeComponent(routeId);
    final json = await _client.getJson('/routes/$encoded');
    return SavedRouteDto.fromJson(json).toDomain();
  }

  Future<RouteSummary> createRoute(CreateRouteRequestDto request) async {
    final json = await _client.postJson('/routes', body: request.toJson());
    return RouteSummaryDto.fromJson(json).toDomain();
  }

  Future<RouteSummary> createRouteFromRawPayload(
    Map<String, dynamic> payload,
  ) async {
    final json = await _client.postJson('/routes', body: payload);
    return RouteSummaryDto.fromJson(json).toDomain();
  }

  Future<RouteSummary> updateRouteMeta(
    String routeId,
    UpdateRouteMetaPatch patch,
  ) async {
    final encoded = Uri.encodeComponent(routeId);
    final json = await _client.patchJson(
      '/routes/$encoded',
      body: patch.toJson(),
    );
    return RouteSummaryDto.fromJson(json).toDomain();
  }

  Future<RouteSummary> setRouteStatsExclusion(
    String routeId, {
    required bool excludeFromStats,
  }) async {
    final encoded = Uri.encodeComponent(routeId);
    final json = await _client.putJson(
      '/routes/$encoded/stats-exclusion',
      body: <String, Object?>{'exclude_from_stats': excludeFromStats},
    );
    return RouteSummaryDto.fromJson(json).toDomain();
  }

  Future<RouteSummary> copyRoute(String routeId, {String? name}) async {
    final encoded = Uri.encodeComponent(routeId);
    final trimmed = name?.trim();
    final json = await _client.postJson(
      '/routes/$encoded/copy',
      body: trimmed != null && trimmed.isNotEmpty
          ? <String, Object?>{'name': trimmed}
          : const <String, Object?>{},
    );
    return RouteSummaryDto.fromJson(json).toDomain();
  }

  Future<void> deleteRoute(String routeId) {
    final encoded = Uri.encodeComponent(routeId);
    return _client.deleteNoContent('/routes/$encoded');
  }

  Future<List<RouteShare>> listRouteShares(String routeId) async {
    final encoded = Uri.encodeComponent(routeId);
    final rawList = await _client.getJsonList('/routes/$encoded/shares');
    return _mapList(rawList, (m) => RouteShareDto.fromJson(m).toDomain());
  }

  Future<RouteShare> upsertRouteShare(
    String routeId, {
    required String userId,
    required RouteSharePermission permission,
  }) async {
    final encoded = Uri.encodeComponent(routeId);
    final json = await _client.postJson(
      '/routes/$encoded/shares',
      body: <String, Object?>{
        'user_id': userId,
        'permission': permission.wireValue,
      },
    );
    return RouteShareDto.fromJson(json).toDomain();
  }

  Future<void> deleteRouteShare(String routeId, String targetUserId) {
    final encodedRoute = Uri.encodeComponent(routeId);
    final encodedUser = Uri.encodeComponent(targetUserId);
    return _client.deleteNoContent('/routes/$encodedRoute/shares/$encodedUser');
  }

  Future<void> leaveSharedRoute(String routeId) {
    final encoded = Uri.encodeComponent(routeId);
    return _client.deleteNoContent('/routes/$encoded/shares/me');
  }

  Future<List<PeerUser>> listPeerUsers() async {
    final rawList = await _client.getJsonList('/users');
    return _mapList(rawList, (m) => PeerUserDto.fromJson(m).toDomain());
  }

  Iterable<Map<String, dynamic>> _asMaps(List<dynamic> rawList) sync* {
    for (final entry in rawList) {
      if (entry is Map<String, dynamic>) {
        yield entry;
      } else if (entry is Map<Object?, Object?>) {
        yield Map<String, dynamic>.from(entry);
      }
    }
  }

  List<T> _mapList<T>(
    List<dynamic> rawList,
    T Function(Map<String, dynamic>) mapper,
  ) {
    return [for (final map in _asMaps(rawList)) mapper(map)];
  }
}
