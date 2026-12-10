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
    final now = (takenAt ?? DateTime.now()).toUtc();
    final tzOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
    final id = _generateId();

    await ref
        .read(photosDaoProvider)
        .enqueuePhoto(
          id: id,
          localFilePath: file.localPath,
          originalFilename: file.filename,
          routeId: routeId,
          localRecordingId: localRecordingId,
          lon: lon,
          lat: lat,
          tzOffsetMinutes: tzOffsetMinutes,
          takenAt: now.toIso8601String(),
        );

    final item = PendingPhotoUploadItem(
      id: id,
      localFilePath: file.localPath,
      originalFilename: file.filename,
      routeId: routeId,
      localRecordingId: localRecordingId,
      lon: lon,
      lat: lat,
      tzOffsetMinutes: tzOffsetMinutes,
      takenAt: now.toIso8601String(),
      status: PendingPhotoStatus.queued,
      attempts: 0,
      createdAt: now,
    );

    if (ref.mounted && !state.items.any((existing) => existing.id == id)) {
      state = state.copyWith(items: [...state.items, item]);
    }
    if (routeId != null && routeId.isNotEmpty) {
      unawaited(flushPending());
    }
    return item;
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
  Future<int> flushPending({bool force = false}) async {
    if (state.isSyncing) return 0;
    final auth = ref.read(authControllerProvider);
    if (auth.status != AuthStatus.authenticated) return 0;

    final transport = await ref
        .read(connectivityAdapterProvider)
        .currentTransport();
    if (!ref.mounted) return 0;
    state = state.copyWith(transport: transport);

    if (transport == NetworkTransport.offline) return 0;
    if (state.wifiOnly && transport != NetworkTransport.wifi) return 0;

    final dao = ref.read(photosDaoProvider);
    final rows = await dao.listPendingUploads();
    if (rows.isEmpty || !ref.mounted) return 0;

    final now = DateTime.now().toUtc();
    state = state.copyWith(isSyncing: true);
    var uploadedCount = 0;

    try {
      for (final row in rows) {
        if (!ref.mounted) break;
        final routeId = row.routeId;
        if (routeId == null || routeId.isEmpty) continue;
        if (!force && row.status == 'failed') continue;
        if (!force &&
            row.nextRetryAt != null &&
            row.nextRetryAt!.isAfter(now)) {
          continue;
        }
        final res = await uploadQueuedPhotoRow(
          row: row,
          routeId: routeId,
          photosDao: dao,
          routesDao: ref.read(routesDaoProvider),
          photosApi: ref.read(photosApiProvider),
          pickerAdapter: ref.read(photoPickerAdapterProvider),
          onProgress: (p) => _setProgress(row.id, p),
          onClearProgress: () => _clearProgress(row.id),
        );
        if (res.outcome == PhotoUploadStepOutcome.uploaded &&
            res.uploaded != null) {
          uploadedCount++;
          if (ref.mounted) {
            unawaited(
              ref
                  .read(routesListControllerProvider.notifier)
                  .refresh(silent: true),
            );
          }
          if (!_uploadedController.isClosed) {
            _uploadedController.add(res.uploaded!);
          }
        } else if (res.outcome == PhotoUploadStepOutcome.stopBatch) {
          break;
        }
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isSyncing: false);
    }
    return uploadedCount;
  }

  void _setProgress(String id, double progress) {
    if (!ref.mounted) return;
    final nextMap = Map<String, double>.from(state.progressById)
      ..[id] = progress;
    state = state.copyWith(
      progressById: nextMap,
      items: [
        for (final item in state.items)
          item.id == id
              ? PendingPhotoUploadItem(
                  id: item.id,
                  localFilePath: item.localFilePath,
                  originalFilename: item.originalFilename,
                  routeId: item.routeId,
                  localRecordingId: item.localRecordingId,
                  lon: item.lon,
                  lat: item.lat,
                  tzOffsetMinutes: item.tzOffsetMinutes,
                  takenAt: item.takenAt,
                  status: PendingPhotoStatus.uploading,
                  attempts: item.attempts,
                  nextRetryAt: item.nextRetryAt,
                  lastError: item.lastError,
                  createdAt: item.createdAt,
                  uploadProgress: progress,
                )
              : item,
      ],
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
