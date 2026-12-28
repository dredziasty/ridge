import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/photos_dao.dart';
import '../../../shared/db/daos/routes_dao.dart';
import '../../../shared/platform/connectivity_adapter.dart';
import '../../../shared/platform/photo_picker_adapter.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../routes/state/routes_list_controller.dart';
import '../api/photos_api.dart';
import '../model/photo_models.dart';
import 'photo_queue_state.dart';
import 'photo_queue_worker.dart';

export 'photo_queue_state.dart';

const String _wifiOnlyPrefKey = 'ridge_photos_wifi_only';

final photoUploadQueueProvider =
    NotifierProvider<PhotoUploadQueueController, PhotoQueueState>(
      PhotoUploadQueueController.new,
    );

/// Persistent offline photo upload queue with Wi-Fi-only preference, exponential
/// backoff retries, and automatic binding of field photos to newly synced routes.
class PhotoUploadQueueController extends Notifier<PhotoQueueState> {
  StreamSubscription<List<PendingPhotoUpload>>? _dbSub;
  StreamSubscription<NetworkTransport>? _netSub;
  final StreamController<RoutePhoto> _uploadedController =
      StreamController<RoutePhoto>.broadcast();
  final Random _random = Random.secure();
  bool _initialized = false;
  Future<int>? _activeFlush;
  bool _rescanRequested = false;
  bool _rescanForce = false;

  /// Emits each server [RoutePhoto] accepted via `POST /routes/{id}/photos` (202).
  Stream<RoutePhoto> get uploadedPhotos => _uploadedController.stream;

  @override
  PhotoQueueState build() {
    ref.onDispose(() {
      unawaited(_dbSub?.cancel());
      _dbSub = null;
      unawaited(_netSub?.cancel());
      _netSub = null;
      unawaited(_uploadedController.close());
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      final cameOnline =
          next.status == AuthStatus.authenticated &&
          next.connectionMode == ConnectionMode.online &&
          (prev?.status != AuthStatus.authenticated ||
              prev?.connectionMode != ConnectionMode.online);
      if (cameOnline) unawaited(flushPending());
    });

    if (!_initialized) {
      _initialized = true;
      _dbSub = ref.read(photosDaoProvider).watchPendingUploads().listen((rows) {
        if (!ref.mounted) return;
        state = state.copyWith(
          items: mapPendingPhotoRows(rows, state.progressById),
        );
      }, onError: (_) {});
      _netSub = ref.read(connectivityAdapterProvider).watchTransport().listen((
        transport,
      ) {
        if (!ref.mounted) return;
        final prev = state.transport;
        state = state.copyWith(transport: transport);
        final allowedNow =
            transport == NetworkTransport.wifi ||
            (transport == NetworkTransport.cellular && !state.wifiOnly);
        if (allowedNow && prev != transport) unawaited(flushPending());
      }, onError: (_) {});
      unawaited(Future.microtask(_hydrate));
    }

    return const PhotoQueueState();
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      final wifiOnly = prefs.getBool(_wifiOnlyPrefKey) ?? false;
      final transport = await ref
          .read(connectivityAdapterProvider)
          .currentTransport();
      final rows = await ref.read(photosDaoProvider).listPendingUploads();
      if (!ref.mounted) return;
      state = state.copyWith(
        wifiOnly: wifiOnly,
        transport: transport,
        items: mapPendingPhotoRows(rows, state.progressById),
      );
      if (ref.read(authControllerProvider).status == AuthStatus.authenticated) {
        unawaited(flushPending());
      }
    } catch (_) {}
  }

  Future<void> setWifiOnly(bool value) async {
    state = state.copyWith(wifiOnly: value);
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setBool(_wifiOnlyPrefKey, value);
    } catch (_) {}
    if (!value) unawaited(flushPending());
  }

  /// Persists a locally captured or picked photo into SQLite and triggers upload if allowed.
  Future<PendingPhotoUploadItem> enqueuePhoto({
    required PickedPhotoFile file,
    String? routeId,
    String? localRecordingId,
    double? lon,
    double? lat,
    DateTime? takenAt,
  }) async {
    final items = await enqueuePhotos(
      files: <PickedPhotoFile>[file],
      routeId: routeId,
      localRecordingId: localRecordingId,
      lon: lon,
      lat: lat,
      takenAt: takenAt,
    );
    return items.single;
  }

  /// Persists a batch of picked photos into SQLite before triggering a single queue flush.
  Future<List<PendingPhotoUploadItem>> enqueuePhotos({
    required List<PickedPhotoFile> files,
    String? routeId,
    String? localRecordingId,
    double? lon,
    double? lat,
    DateTime? takenAt,
  }) async {
    final created = await persistPendingPhotoBatch(
      files: files,
      photosDao: ref.read(photosDaoProvider),
      generateId: _generateId,
      routeId: routeId,
      localRecordingId: localRecordingId,
      lon: lon,
      lat: lat,
      takenAt: takenAt,
    );
    if (created.isEmpty) return created;

    if (ref.mounted) {
      final merged = appendUniquePendingPhotos(state.items, created);
      if (!identical(merged, state.items)) {
        state = state.copyWith(items: merged);
      }
    }
    if (routeId != null && routeId.isNotEmpty) {
      unawaited(flushPending());
    }
    return created;
  }

  Future<int> bindRecordingPhotosToRoute({
    required String localRecordingId,
    required String routeId,
  }) async {
    final count = await ref
        .read(photosDaoProvider)
        .bindRecordingPhotosToRoute(
          localRecordingId: localRecordingId,
          routeId: routeId,
        );
    if (count > 0) unawaited(flushPending(force: true));
    return count;
  }

  Future<void> discardRecordingPhotos(String localRecordingId) async {
    final removed = await ref
        .read(photosDaoProvider)
        .deletePendingForRecording(localRecordingId);
    final picker = ref.read(photoPickerAdapterProvider);
    for (final row in removed) {
      await picker.deleteLocalFile(row.localFilePath);
    }
  }

  Future<void> cancelUpload(String id) async {
    final dao = ref.read(photosDaoProvider);
    final row = await dao.getPendingById(id);
    await dao.deletePendingUpload(id);
    if (row != null) {
      await ref
          .read(photoPickerAdapterProvider)
          .deleteLocalFile(row.localFilePath);
    }
  }

  Future<void> retryUpload(String id) async {
    await ref.read(photosDaoProvider).resetForImmediateRetry(id);
    await flushPending(force: true);
  }

  /// Flushes eligible queued photos respecting connectivity, Wi-Fi-only preference, and backoff.
  /// Acquires a synchronous single-flight guard before any async I/O so concurrent triggers
  /// coalesce into one drain loop without duplicating uploads.
  Future<int> flushPending({bool force = false}) {
    final existing = _activeFlush;
    if (existing != null) {
      _rescanRequested = true;
      if (force) _rescanForce = true;
      return existing;
    }
    final run = _runFlushLoop(initialForce: force);
    _activeFlush = run;
    return run;
  }

  Future<int> _runFlushLoop({required bool initialForce}) async {
    var uploadedCount = 0;
    var nextForce = initialForce;
    var markedSyncing = false;

    try {
      while (ref.mounted) {
        final passForce = nextForce || _rescanForce;
        _rescanRequested = false;
        _rescanForce = false;
        nextForce = false;

        final auth = ref.read(authControllerProvider);
        if (auth.status != AuthStatus.authenticated) break;

        final transport = await ref
            .read(connectivityAdapterProvider)
            .currentTransport();
        if (!ref.mounted) break;
        state = state.copyWith(transport: transport);

        final blocked =
            transport == NetworkTransport.offline ||
            (state.wifiOnly && transport != NetworkTransport.wifi);
        if (blocked) {
          if (!_consumePendingRescan()) break;
          nextForce = _rescanForce;
          continue;
        }

        final dao = ref.read(photosDaoProvider);
        final effectiveForce = passForce || _rescanForce;
        _rescanRequested = false;
        _rescanForce = false;

        final rows = await dao.listPendingUploads();
        if (!ref.mounted) break;

        final now = DateTime.now().toUtc();
        final eligible = rows
            .where(
              (r) =>
                  isPendingPhotoRowEligible(r, force: effectiveForce, now: now),
            )
            .toList(growable: false);

        if (eligible.isEmpty) {
          if (!_consumePendingRescan()) break;
          nextForce = _rescanForce;
          continue;
        }

        if (!markedSyncing) {
          markedSyncing = true;
          state = state.copyWith(isSyncing: true);
        }

        final batch = await uploadEligiblePhotoBatch(
          rows: eligible,
          isMounted: () => ref.mounted,
          photosDao: dao,
          routesDao: ref.read(routesDaoProvider),
          photosApi: ref.read(photosApiProvider),
          pickerAdapter: ref.read(photoPickerAdapterProvider),
          onProgress: _setProgress,
          onClearProgress: _clearProgress,
          onUploaded: _handlePhotoUploaded,
        );
        uploadedCount += batch.uploadedCount;

        if (!_rescanRequested || (batch.stoppedBatch && !_rescanForce)) break;
        nextForce = _rescanForce;
      }
    } finally {
      _activeFlush = null;
      _rescanRequested = false;
      _rescanForce = false;
      if (markedSyncing && ref.mounted) {
        state = state.copyWith(isSyncing: false);
      }
    }
    return uploadedCount;
  }

  bool _consumePendingRescan() => _rescanRequested;

  void _handlePhotoUploaded(String localId, RoutePhoto photo) {
    if (ref.mounted) {
      state = state.copyWith(
        items: state.items
            .where((item) => item.id != localId)
            .toList(growable: false),
      );
      unawaited(
        ref.read(routesListControllerProvider.notifier).refresh(silent: true),
      );
    }
    if (!_uploadedController.isClosed) _uploadedController.add(photo);
  }

  void _setProgress(String id, double progress) {
    if (!ref.mounted) return;
    final nextMap = Map<String, double>.from(state.progressById)
      ..[id] = progress;
    state = state.copyWith(
      progressById: nextMap,
      items: updatePendingPhotoProgress(state.items, id, progress),
    );
  }

  void _clearProgress(String id) {
    if (!ref.mounted || !state.progressById.containsKey(id)) return;
    final nextMap = Map<String, double>.from(state.progressById)..remove(id);
    state = state.copyWith(progressById: nextMap);
  }

  String _generateId() {
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rand = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    return 'phu_${ts}_$rand';
  }
}
