import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/offline_packs_dao.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/geo/corridor_builder.dart';
import '../../../shared/platform/offline_map_adapter.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../routes/api/routes_api.dart';
import '../../routes/model/route_detail_models.dart';
import '../../routes/state/route_cache_mapper.dart';
import '../api/places_api.dart';
import '../model/map_models.dart';
import '../model/map_style_builder.dart';
import '../model/offline_pack_models.dart';
import 'map_controller.dart';
import 'offline_pack_runner.dart';

export '../model/offline_pack_models.dart';

final offlinePackManagerProvider =
    NotifierProvider<OfflinePackManager, OfflinePacksState>(
      OfflinePackManager.new,
    );

/// Orchestrates per-route 1.5 km corridor offline map downloads, Drift persistence,
/// live progress reporting, cancel cleanup, partial-failure retry, and region deletion.
class OfflinePackManager extends Notifier<OfflinePacksState> {
  StreamSubscription<List<OfflinePack>>? _packsSub;
  final Map<String, ActiveOfflineDownloadHandle> _handles = {};
  bool _initialized = false;

  @override
  OfflinePacksState build() {
    ref.onDispose(() {
      unawaited(_packsSub?.cancel());
      _packsSub = null;
      for (final handle in _handles.values) {
        unawaited(handle.abort());
      }
      _handles.clear();
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (next.status == AuthStatus.unauthenticated) {
        unawaited(_cancelAllDownloads());
      }
    });

    if (!_initialized) {
      _initialized = true;
      _packsSub = ref.read(offlinePacksDaoProvider).watchPacks().listen((rows) {
        if (!ref.mounted) return;
        final mapped = rows.map(offlinePackFromRow).toList(growable: false);
        state = state.copyWith(packs: mapped, isLoading: false);
      });
    }

    return const OfflinePacksState();
  }

  /// Downloads a per-route 1.5 km corridor pack (raster basemap + vector trails + route + POIs).
  Future<void> downloadRoutePack({
    required SavedRoute route,
    required BasemapProvider basemap,
    required int maxZoom,
    required bool includeVectorTrails,
  }) async {
    final routeId = route.id;
    if (_handles.containsKey(routeId)) return;

    final serverUrl = ref.read(authControllerProvider).serverConfig?.apiBaseUrl;
    if (serverUrl == null || serverUrl.isEmpty) {
      _setNotice('Brak skonfigurowanego adresu serwera Ridge.');
      return;
    }

    final adapter = ref.read(offlineMapAdapterProvider);
    if (!adapter.isSupported) {
      _setNotice(
        'Pobieranie map offline jest obsługiwane na Androidzie i iOS.',
      );
      return;
    }
    if (route.routeCoords.isEmpty) {
      _setNotice('Trasa nie zawiera geometrii śladu do pobrania.');
      return;
    }

    final mapConfig = ref.read(mapControllerProvider).mapConfig;
    final trailsUrl = includeVectorTrails ? mapConfig?.trailsTilesUrl : null;
    final effectiveTrails = trailsUrl != null && trailsUrl.trim().isNotEmpty;
    final estimate = estimateCorridorTiles(
      coords: route.routeCoords,
      providerMaxZoom: basemap.maxZoom,
      basemapGroup: basemap.group,
      zoomCeiling: maxZoom,
      includeVectorTrails: effectiveTrails,
      isRetinaTiles: basemap.url.contains('@2x'),
      tileSize: basemap.tileSize,
    );
    if (estimate.boxes.isEmpty) {
      _setNotice('Nie udało się wyznaczyć korytarza trasy.');
      return;
    }

    final packId = 'route_$routeId';
    final packsDao = ref.read(offlinePacksDaoProvider);
    final routesDao = ref.read(routesDaoProvider);

    await _ensureRouteAndPlacesCached(route);
    if (!ref.mounted) return;

    final previous = await packsDao.getPackByRouteId(routeId);
    if (previous != null) {
      await cleanupOfflinePackFiles(
        adapter,
        packId: previous.id,
        regionIds: decodeRegionIdsJson(previous.regionIdsJson),
      );
    }

    final styleJson = MapStyleBuilder.buildStyleJson(
      serverUrl: serverUrl,
      basemap: basemap,
      showVectorTrails: effectiveTrails,
      trailsTilesUrl: trailsUrl,
      isDarkTheme: true,
    );
    final styleUrl = await adapter.writeStyleFile(
      packId: packId,
      styleJson: styleJson,
    );

    final handle = ActiveOfflineDownloadHandle(
      packId: packId,
      routeId: routeId,
    );
    _handles[routeId] = handle;

    await packsDao.upsertPack(
      buildOfflinePackCompanion(
        packId: packId,
        routeId: routeId,
        routeName: route.name,
        basemap: basemap,
        estimate: estimate,
        status: OfflinePackStatus.downloading,
        sizeBytes: 0,
        tileCount: 0,
        regionIds: const <int>[],
      ),
    );
    await routesDao.setOfflineReady(routeId, ready: false);
    _setLiveProgress(
      routeId,
      OfflineDownloadProgressState(
        packId: packId,
        routeId: routeId,
        completedBoxes: 0,
        totalBoxes: estimate.boxes.length,
        completedTiles: 0,
        estimatedTotalTiles: estimate.totalTileCount,
        downloadedBytes: 0,
        progress: 0.0,
      ),
    );

    try {
      final result = await runCorridorDownload(
        adapter: adapter,
        handle: handle,
        styleUrl: styleUrl,
        estimate: estimate,
        onProgress: (p) => _setLiveProgress(routeId, p),
      );

      if (handle.cancelled) {
        await cleanupOfflinePackFiles(
          adapter,
          packId: packId,
          regionIds: result.regionIds,
        );
        await packsDao.deletePackById(packId);
        await routesDao.setOfflineReady(routeId, ready: false);
        return;
      }

      final succeeded = result.failureMessage == null;
      await packsDao.upsertPack(
        buildOfflinePackCompanion(
          packId: packId,
          routeId: routeId,
          routeName: route.name,
          basemap: basemap,
          estimate: estimate,
          status: succeeded
              ? OfflinePackStatus.ready
              : (result.regionIds.isNotEmpty
                    ? OfflinePackStatus.partial
                    : OfflinePackStatus.failed),
          sizeBytes: result.bytes,
          tileCount: result.tiles,
          regionIds: result.regionIds,
          downloadedAt: succeeded ? DateTime.now().toUtc() : null,
          errorMessage: result.failureMessage,
        ),
      );
      await routesDao.setOfflineReady(routeId, ready: succeeded);
    } finally {
      await adapter.deleteStyleFile(packId);
      _handles.remove(routeId);
      _setLiveProgress(routeId, null);
    }
  }

  /// Cancels an active download and cleans up all partial native regions and DB rows.
  Future<void> cancelDownload(String routeId) async {
    final handle = _handles[routeId];
    if (handle == null) return;
    handle.cancelled = true;
    final current = state.activeDownloads[routeId];
    if (current != null && ref.mounted) {
      _setLiveProgress(routeId, current.copyWith(isCancelling: true));
    }
    await handle.abort();
  }

  /// Retries or refreshes an existing pack using its saved basemap and zoom ceiling.
  Future<void> retryOrRefreshPack(OfflinePackRecord pack) async {
    final routeId = pack.routeId;
    if (routeId == null || routeId.isEmpty) return;

    final mapState = ref.read(mapControllerProvider);
    final basemap =
        mapState.mapConfig?.resolveBasemap(pack.basemapId) ??
        mapState.activeBasemap;
    if (basemap == null) {
      _setNotice('Brak aktywnej mapy bazowej — połącz się z serwerem.');
      return;
    }

    SavedRoute? route;
    try {
      route = await ref.read(routesApiProvider).fetchRouteDetail(routeId);
    } catch (_) {
      final cachedRow = await ref.read(routesDaoProvider).getRouteById(routeId);
      if (cachedRow != null) route = savedRouteFromRow(cachedRow);
    }

    if (route == null || !route.hasGeometry) {
      _setNotice('Nie udało się wczytać geometrii trasy do odświeżenia.');
      return;
    }

    await downloadRoutePack(
      route: route,
      basemap: basemap,
      maxZoom: pack.maxZoom,
      includeVectorTrails: mapState.trailsAvailable,
    );
  }

  /// Deletes a pack's MapLibre regions, style file, and Drift metadata.
  Future<void> deletePack(OfflinePackRecord pack) async {
    if (pack.routeId != null && _handles.containsKey(pack.routeId)) {
      await cancelDownload(pack.routeId!);
    }
    final adapter = ref.read(offlineMapAdapterProvider);
    await cleanupOfflinePackFiles(
      adapter,
      packId: pack.id,
      regionIds: pack.regionIds,
    );
    await ref.read(offlinePacksDaoProvider).deletePackById(pack.id);
    if (pack.routeId != null) {
      await ref
          .read(routesDaoProvider)
          .setOfflineReady(pack.routeId!, ready: false);
    }
    try {
      await adapter.packDatabase();
    } catch (_) {}
  }

  /// Clears MapLibre's ambient tile cache without removing saved offline route packs.
  Future<void> clearAmbientCache() async {
    if (state.isClearingCache) return;
    state = state.copyWith(isClearingCache: true, clearNotice: true);
    try {
      final adapter = ref.read(offlineMapAdapterProvider);
      await adapter.clearAmbientCache();
      await adapter.packDatabase();
      _setNotice('Wyczyszczono tymczasową pamięć podręczną mapy.');
    } catch (_) {
      _setNotice('Nie udało się wyczyścić pamięci podręcznej mapy.');
    } finally {
      if (ref.mounted) state = state.copyWith(isClearingCache: false);
    }
  }

  Future<void> _ensureRouteAndPlacesCached(SavedRoute route) async {
    final dao = ref.read(routesDaoProvider);
    await dao.upsertRouteDetail(savedRouteToDetailCompanion(route));
    final existingPlaces = await dao.listRoutePlaces(route.id);
    if (existingPlaces.isEmpty && route.routeCoords.length >= 2) {
      try {
        final fetched = await ref
            .read(placesApiProvider)
            .fetchPlacesAlongRoute(route.routeCoords);
        await dao.replaceRoutePlaces(
          route.id,
          fetched
              .map((p) => routePlaceToCompanion(route.id, p))
              .toList(growable: false),
        );
      } catch (_) {}
    }
  }

  Future<void> _cancelAllDownloads() async {
    for (final routeId in _handles.keys.toList(growable: false)) {
      await cancelDownload(routeId);
    }
  }

  void _setLiveProgress(String routeId, OfflineDownloadProgressState? next) {
    if (!ref.mounted) return;
    final updated = Map<String, OfflineDownloadProgressState>.of(
      state.activeDownloads,
    );
    next == null ? updated.remove(routeId) : updated[routeId] = next;
    state = state.copyWith(activeDownloads: updated);
  }

  void _setNotice(String message) {
    if (ref.mounted) state = state.copyWith(noticeMessage: message);
  }

  void clearNotice() {
    if (state.noticeMessage != null) state = state.copyWith(clearNotice: true);
  }
}
