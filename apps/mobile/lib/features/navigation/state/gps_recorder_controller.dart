import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/db/app_database.dart';
import '../../../shared/db/daos/recordings_dao.dart';
import '../../../shared/platform/recorder_service.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../photos/state/photo_upload_queue.dart';
import '../../routes/state/routes_list_controller.dart';
import '../model/recording_models.dart';
import 'recording_draft_actions.dart';
import 'route_upload_queue.dart';

const String _recorderPresetPrefKey = 'ridge_gps_recorder_preset';

final gpsRecorderControllerProvider =
    NotifierProvider<GpsRecorderController, RecordingState>(
      GpsRecorderController.new,
    );

/// Orchestrates background GPS track recording, SQLite crash recovery,
/// parallel navigation+recording, offline `POST /routes` sync, and GPX export.
class GpsRecorderController extends Notifier<RecordingState> {
  StreamSubscription<RecorderServiceEvent>? _serviceSub;
  StreamSubscription<List<PendingRouteUpload>>? _uploadsSub;
  final Random _random = Random.secure();
  bool _initialized = false;

  @override
  RecordingState build() {
    ref.onDispose(() {
      unawaited(_serviceSub?.cancel());
      _serviceSub = null;
      unawaited(_uploadsSub?.cancel());
      _uploadsSub = null;
    });

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      final cameOnline =
          next.status == AuthStatus.authenticated &&
          next.connectionMode == ConnectionMode.online &&
          (prev?.status != AuthStatus.authenticated ||
              prev?.connectionMode != ConnectionMode.online);
      if (cameOnline) unawaited(flushPendingUploads());
    });

    if (!_initialized) {
      _initialized = true;
      _serviceSub = ref
          .read(recorderServiceProvider)
          .events
          .listen(_handleServiceEvent);
      _uploadsSub = ref
          .read(recordingsDaoProvider)
          .watchPendingUploads()
          .listen((rows) {
            if (ref.mounted) {
              state = state.copyWith(pendingUploadCount: rows.length);
            }
          }, onError: (_) {});
      unawaited(Future.microtask(_hydrateAndRecover));
    }

    return const RecordingState();
  }

  Future<void> _hydrateAndRecover() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      final savedPreset = prefs.getString(_recorderPresetPrefKey);
      if (ref.mounted && savedPreset != null) {
        state = state.copyWith(preset: parseRecordingPreset(savedPreset));
      }
    } catch (_) {}

    try {
      final running = await ref.read(recorderServiceProvider).isRunning();
      final bundle = await ref
          .read(recordingDraftActionsProvider)
          .loadUnfinishedSessionBundle(loadPoints: running);
      if (!ref.mounted) return;
      if (bundle != null) {
        if (running) {
          final s = bundle.session;
          state = state.withActiveSession(
            status: bundle.isPaused
                ? RecordingStatus.paused
                : RecordingStatus.recording,
            sessionId: s.sessionId,
            preset: s.preset,
            startedAt: s.startedAt,
            elapsedSec: s.elapsedSec,
            distanceM: s.distanceM,
            ascentM: s.ascentM,
            points: bundle.points,
          );
        } else {
          state = state.copyWith(recoveredSession: bundle.session);
        }
      }
    } catch (_) {}

    if (ref.mounted &&
        ref.read(authControllerProvider).connectionMode ==
            ConnectionMode.online) {
      unawaited(flushPendingUploads());
    }
  }

  Future<RecorderPermissionsSnapshot> checkPermissions() =>
      ref.read(recorderServiceProvider).checkPermissions();

  Future<void> setPreset(RecordingPreset preset) async {
    state = state.copyWith(preset: preset);
    try {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      await prefs.setString(_recorderPresetPrefKey, preset.wireValue);
    } catch (_) {}
  }

  Future<void> startRecording({RecordingPreset? preset}) async {
    if (state.isActive) return;
    final activePreset = preset ?? state.preset;
    final now = DateTime.now().toUtc();
    final rand = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    final sid = 'rec_${now.millisecondsSinceEpoch}_$rand';

    await ref
        .read(recordingDraftActionsProvider)
        .createSession(id: sid, preset: activePreset, startedAt: now);
    await ref
        .read(recorderServiceProvider)
        .start(
          sessionId: sid,
          preset: activePreset,
          initialDistanceM: 0.0,
          initialAscentM: 0.0,
          initialElapsedSec: 0,
          initialSeq: 0,
        );
    if (!ref.mounted) return;
    state = state.withActiveSession(
      status: RecordingStatus.recording,
      sessionId: sid,
      preset: activePreset,
      startedAt: now,
    );
  }

  Future<void> resumeRecoveredSession() async {
    final rec = state.recoveredSession;
    if (rec == null) return;
    final actions = ref.read(recordingDraftActionsProvider);
    final pts = await actions.loadSessionPoints(rec.sessionId);
    await actions.updateSessionProgress(
      sessionId: rec.sessionId,
      status: 'recording',
    );
    await ref
        .read(recorderServiceProvider)
        .start(
          sessionId: rec.sessionId,
          preset: rec.preset,
          initialDistanceM: rec.distanceM,
          initialAscentM: rec.ascentM,
          initialElapsedSec: rec.elapsedSec,
          initialSeq: pts.isNotEmpty ? pts.last.seq + 1 : 0,
        );
    if (!ref.mounted) return;
    state = state.withActiveSession(
      status: RecordingStatus.recording,
      sessionId: rec.sessionId,
      preset: rec.preset,
      startedAt: rec.startedAt,
      elapsedSec: rec.elapsedSec,
      distanceM: rec.distanceM,
      ascentM: rec.ascentM,
      points: pts,
    );
  }

  Future<FinishedRecordingDraft?> finalizeRecoveredSession() async {
    final rec = state.recoveredSession;
    if (rec == null) return null;
    final pts = await ref
        .read(recordingDraftActionsProvider)
        .loadSessionPoints(rec.sessionId);
    state = state.copyWith(recoveredSession: null);
    return FinishedRecordingDraft(
      sessionId: rec.sessionId,
      startedAt: rec.startedAt,
      elapsedSec: rec.elapsedSec,
      distanceM: rec.distanceM,
      ascentM: rec.ascentM,
      points: pts,
    );
  }

  Future<void> discardRecoveredSession() async {
    final rec = state.recoveredSession;
    if (rec == null) return;
    await ref.read(recordingDraftActionsProvider).discardDraft(rec.sessionId);
    if (ref.mounted) state = state.copyWith(recoveredSession: null);
  }

  Future<void> pauseRecording() async {
    if (!state.isRecording || state.sessionId == null) return;
    await ref.read(recorderServiceProvider).pause();
    await ref
        .read(recordingDraftActionsProvider)
        .updateSessionProgress(
          sessionId: state.sessionId!,
          status: 'paused',
          elapsedSec: state.elapsedSec,
          distanceM: state.distanceM,
          ascentM: state.ascentM,
        );
    if (ref.mounted) state = state.copyWith(status: RecordingStatus.paused);
  }

  Future<void> resumeRecording() async {
    if (!state.isPaused || state.sessionId == null) return;
    await ref.read(recorderServiceProvider).resume();
    await ref
        .read(recordingDraftActionsProvider)
        .updateSessionProgress(
          sessionId: state.sessionId!,
          status: 'recording',
        );
    if (ref.mounted) state = state.copyWith(status: RecordingStatus.recording);
  }

  Future<FinishedRecordingDraft?> stopAndBuildDraft() async {
    final sid = state.sessionId;
    if (!state.isActive || sid == null) return null;
    await ref.read(recorderServiceProvider).stop();
    final actions = ref.read(recordingDraftActionsProvider);
    await actions.updateSessionProgress(
      sessionId: sid,
      status: 'finished',
      elapsedSec: state.elapsedSec,
      distanceM: state.distanceM,
      ascentM: state.ascentM,
    );
    final loaded = await actions.loadSessionPoints(sid);
    final draft = FinishedRecordingDraft(
      sessionId: sid,
      startedAt: state.startedAt ?? DateTime.now().toUtc(),
      elapsedSec: state.elapsedSec,
      distanceM: state.distanceM,
      ascentM: state.ascentM,
      points: loaded.isNotEmpty ? loaded : state.points,
    );
    if (ref.mounted) state = state.clearedToIdle();
    return draft;
  }

  Future<void> discardDraft(String sessionId) =>
      ref.read(recordingDraftActionsProvider).discardDraft(sessionId);

  Future<RouteUploadOutcome> saveDraft({
    required FinishedRecordingDraft draft,
    required String name,
    required List<String> tags,
    required String? tripDate,
    required bool excludeFromStats,
  }) async {
    final outcome = await ref
        .read(recordingDraftActionsProvider)
        .saveDraft(
          draft: draft,
          name: name,
          tags: tags,
          tripDate: tripDate,
          excludeFromStats: excludeFromStats,
        );
    if (outcome.createdRoute != null && ref.mounted) {
      ref
          .read(routesListControllerProvider.notifier)
          .upsertRouteInList(outcome.createdRoute!);
      unawaited(ref.read(photoUploadQueueProvider.notifier).flushPending());
    }
    return outcome;
  }

  Future<void> exportDraftAsGpx({
    required FinishedRecordingDraft draft,
    required String name,
  }) => ref
      .read(recordingDraftActionsProvider)
      .exportDraftAsGpx(draft: draft, name: name);

  Future<int> flushPendingUploads() async {
    if (state.isSyncingUploads) return 0;
    state = state.copyWith(isSyncingUploads: true);
    try {
      final synced = await ref
          .read(recordingDraftActionsProvider)
          .flushPendingUploads();
      if (ref.mounted) {
        final routesNotifier = ref.read(routesListControllerProvider.notifier);
        for (final route in synced) {
          routesNotifier.upsertRouteInList(route);
        }
        if (synced.isNotEmpty) {
          unawaited(ref.read(photoUploadQueueProvider.notifier).flushPending());
        }
      }
      return synced.length;
    } finally {
      if (ref.mounted) state = state.copyWith(isSyncingUploads: false);
    }
  }

  void _handleServiceEvent(RecorderServiceEvent event) {
    if (!ref.mounted) return;
    if (event is RecorderPointEvent &&
        event.sessionId == state.sessionId &&
        !event.persistedByService) {
      unawaited(
        ref
            .read(recordingDraftActionsProvider)
            .persistPointEvent(event)
            .catchError((_) {}),
      );
    }
    final next = reduceRecorderEvent(state, event);
    if (!identical(next, state)) state = next;
  }
}
