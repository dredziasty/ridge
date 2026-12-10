import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/geo/gpx_codec.dart';
import '../../../shared/platform/gpx_file_adapter.dart';
import '../../map/model/map_models.dart';
import '../../map/state/map_controller.dart';
import '../../navigation/state/route_upload_queue.dart';
import '../model/route_detail_models.dart';
import 'routes_list_controller.dart';

const Object _gpxSentinel = Object();

@immutable
class GpxImportState {
  const GpxImportState({
    this.pendingTrack,
    this.isSaving = false,
    this.errorMessage,
  });

  final ParsedGpxTrack? pendingTrack;
  final bool isSaving;
  final String? errorMessage;

  bool get hasPendingImport => pendingTrack != null;

  GpxImportState copyWith({
    Object? pendingTrack = _gpxSentinel,
    bool? isSaving,
    Object? errorMessage = _gpxSentinel,
  }) {
    return GpxImportState(
      pendingTrack: identical(pendingTrack, _gpxSentinel)
          ? this.pendingTrack
          : pendingTrack as ParsedGpxTrack?,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: identical(errorMessage, _gpxSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

final gpxImportControllerProvider =
    NotifierProvider<GpxImportController, GpxImportState>(
      GpxImportController.new,
    );

/// Orchestrates `.gpx` file import (`file_picker` & Android `"Open with Ridge"`),
/// map preview, saving via `POST /routes`, and offline `.gpx` export via `share_plus`.
class GpxImportController extends Notifier<GpxImportState> {
  StreamSubscription<IncomingGpxFile>? _intentSub;
  bool _initialized = false;

  @override
  GpxImportState build() {
    ref.onDispose(() {
      unawaited(_intentSub?.cancel());
      _intentSub = null;
    });

    if (!_initialized) {
      _initialized = true;
      final adapter = ref.read(gpxFileAdapterProvider);
      _intentSub = adapter.watchIncomingIntents().listen(_loadIncomingGpx);
      unawaited(Future.microtask(_checkInitialIntent));
    }

    return const GpxImportState();
  }

  Future<void> _checkInitialIntent() async {
    try {
      final initial = await ref
          .read(gpxFileAdapterProvider)
          .consumeInitialIntent();
      if (initial != null && ref.mounted) {
        _loadIncomingGpx(initial);
      }
    } catch (_) {}
  }

  /// Opens the native file picker for a `.gpx` file, parses it, and previews it on `Mapa`.
  Future<bool> pickAndPreviewGpx() async {
    try {
      final file = await ref.read(gpxFileAdapterProvider).pickGpxFile();
      if (file == null || !ref.mounted) return false;
      return _loadIncomingGpx(file);
    } on GpxParseException catch (err) {
      if (ref.mounted) {
        state = state.copyWith(errorMessage: err.message);
      }
      return false;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          errorMessage: 'Nie udało się odczytać pliku GPX.',
        );
      }
      return false;
    }
  }

  bool _loadIncomingGpx(IncomingGpxFile file) {
    try {
      final parsed = GpxCodec.parse(file.content, fallbackName: file.fileName);
      state = state.copyWith(pendingTrack: parsed, errorMessage: null);
      ref
          .read(mapControllerProvider.notifier)
          .showRouteOverlay(
            MapRouteOverlay(
              routeId: '__gpx_preview__',
              name: parsed.name,
              distanceKm: parsed.distanceKm,
              coords: parsed.coords,
              bounds: parsed.bounds,
            ),
          );
      return true;
    } on GpxParseException catch (err) {
      state = state.copyWith(errorMessage: err.message);
      return false;
    }
  }

  void cancelPreview() {
    if (ref.read(mapControllerProvider).activeRouteOverlay?.routeId ==
        '__gpx_preview__') {
      ref.read(mapControllerProvider.notifier).clearRouteOverlay();
    }
    state = state.copyWith(pendingTrack: null, errorMessage: null);
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }

  /// Saves the previewed GPX track via `POST /routes` (`source: "gpx"`, `elevation_profile: null`)
  /// or enqueues it offline when no server connection is available.
  Future<RouteUploadOutcome?> savePendingTrack({
    required String name,
    required List<String> tags,
    required String? tripDate,
    required bool excludeFromStats,
  }) async {
    final track = state.pendingTrack;
    if (track == null || state.isSaving) return null;

    state = state.copyWith(isSaving: true, errorMessage: null);
    try {
      final request = RouteUploadQueue.buildGpxCreatePayload(
        name: name,
        coords: track.coords,
        distanceKm: track.distanceKm,
        trackTimestamps: track.timestamps,
        tags: tags,
        tripDate: tripDate ?? track.tripDate,
      );
      final outcome = await ref
          .read(routeUploadQueueProvider)
          .submitOrEnqueue(
            request: request,
            excludeFromStats: excludeFromStats,
          );
      if (!ref.mounted) return outcome;
      if (outcome.createdRoute != null) {
        ref
            .read(routesListControllerProvider.notifier)
            .upsertRouteInList(outcome.createdRoute!);
      }
      cancelPreview();
      return outcome;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(errorMessage: 'Nie udało się zapisać trasy.');
      }
      return null;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isSaving: false);
      }
    }
  }

  /// Exports any cached `SavedRoute` to GPX 1.1 and opens the system share sheet offline.
  Future<void> exportSavedRoute(SavedRoute route) async {
    if (!route.hasGeometry) {
      throw const GpxParseException('Brak zapisanej geometrii śladu.');
    }
    final xml = GpxCodec.serialize(
      name: route.name,
      coords: route.routeCoords,
      elevationProfile: route.elevationProfile,
    );
    await ref
        .read(gpxFileAdapterProvider)
        .exportAndShareGpx(
          fileName: GpxCodec.sanitizeFilename(route.name),
          gpxXml: xml,
        );
  }
}
