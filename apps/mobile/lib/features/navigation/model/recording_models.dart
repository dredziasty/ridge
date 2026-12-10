import 'package:flutter/foundation.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/geo/gps_track_filter.dart';
import '../../../shared/platform/recorder_contract.dart';

export '../../../shared/geo/gps_track_filter.dart'
    show
        FilteredPointResult,
        GpsTrackFilter,
        RecordedTrackPoint,
        RecordingPreset,
        formatElapsedHms,
        parseRecordingPreset;

const Object _recSentinel = Object();

/// Active lifecycle state of the background GPS recorder.
enum RecordingStatus { idle, recording, paused }

/// Snapshot of Android/iOS permissions required for reliable locked-screen GPS recording.
@immutable
class RecordingPermissionsStatus {
  const RecordingPermissionsStatus({
    required this.foregroundLocation,
    required this.backgroundLocation,
    required this.notifications,
    required this.ignoringBatteryOptimizations,
  });

  final bool foregroundLocation;
  final bool backgroundLocation;
  final bool notifications;
  final bool ignoringBatteryOptimizations;

  bool get isFullyReady =>
      foregroundLocation && backgroundLocation && notifications;

  bool get canStartRecording => foregroundLocation;
}

/// Metadata for an unfinished session detected in SQLite on app startup (crash recovery).
@immutable
class RecoveredRecordingSession {
  const RecoveredRecordingSession({
    required this.sessionId,
    required this.preset,
    required this.startedAt,
    required this.elapsedSec,
    required this.distanceM,
    required this.ascentM,
    required this.pointCount,
  });

  final String sessionId;
  final RecordingPreset preset;
  final DateTime startedAt;
  final int elapsedSec;
  final double distanceM;
  final double ascentM;
  final int pointCount;
}

/// Completed track payload handed off to `SaveRecordingSheet`.
@immutable
class FinishedRecordingDraft {
  const FinishedRecordingDraft({
    required this.sessionId,
    required this.startedAt,
    required this.elapsedSec,
    required this.distanceM,
    required this.ascentM,
    required this.points,
  });

  final String sessionId;
  final DateTime startedAt;
  final int elapsedSec;
  final double distanceM;
  final double ascentM;
  final List<RecordedTrackPoint> points;

  double get distanceKm => distanceM / 1000.0;
}

/// Immutable state owned by `GpsRecorderController`.
@immutable
class RecordingState {
  const RecordingState({
    this.status = RecordingStatus.idle,
    this.sessionId,
    this.preset = RecordingPreset.balanced,
    this.startedAt,
    this.elapsedSec = 0,
    this.distanceM = 0.0,
    this.ascentM = 0.0,
    this.currentAltitudeM,
    this.points = const <RecordedTrackPoint>[],
    this.recoveredSession,
    this.pendingUploadCount = 0,
    this.isSyncingUploads = false,
    this.errorMessage,
  });

  final RecordingStatus status;
  final String? sessionId;
  final RecordingPreset preset;
  final DateTime? startedAt;
  final int elapsedSec;
  final double distanceM;
  final double ascentM;
  final double? currentAltitudeM;
  final List<RecordedTrackPoint> points;
  final RecoveredRecordingSession? recoveredSession;
  final int pendingUploadCount;
  final bool isSyncingUploads;
  final String? errorMessage;

  bool get isActive =>
      status == RecordingStatus.recording || status == RecordingStatus.paused;
  bool get isRecording => status == RecordingStatus.recording;
  bool get isPaused => status == RecordingStatus.paused;
  double get distanceKm => distanceM / 1000.0;

  List<GeoCoord> get trackCoords =>
      points.map((p) => p.coord).toList(growable: false);

  RecordingState copyWith({
    RecordingStatus? status,
    Object? sessionId = _recSentinel,
    RecordingPreset? preset,
    Object? startedAt = _recSentinel,
    int? elapsedSec,
    double? distanceM,
    double? ascentM,
    Object? currentAltitudeM = _recSentinel,
    List<RecordedTrackPoint>? points,
    Object? recoveredSession = _recSentinel,
    int? pendingUploadCount,
    bool? isSyncingUploads,
    Object? errorMessage = _recSentinel,
  }) {
    return RecordingState(
      status: status ?? this.status,
      sessionId: identical(sessionId, _recSentinel)
          ? this.sessionId
          : sessionId as String?,
      preset: preset ?? this.preset,
      startedAt: identical(startedAt, _recSentinel)
          ? this.startedAt
          : startedAt as DateTime?,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      distanceM: distanceM ?? this.distanceM,
      ascentM: ascentM ?? this.ascentM,
      currentAltitudeM: identical(currentAltitudeM, _recSentinel)
          ? this.currentAltitudeM
          : currentAltitudeM as double?,
      points: points ?? this.points,
      recoveredSession: identical(recoveredSession, _recSentinel)
          ? this.recoveredSession
          : recoveredSession as RecoveredRecordingSession?,
      pendingUploadCount: pendingUploadCount ?? this.pendingUploadCount,
      isSyncingUploads: isSyncingUploads ?? this.isSyncingUploads,
      errorMessage: identical(errorMessage, _recSentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  /// Returns an active recording state hydrated from a new or recovered session.
  RecordingState withActiveSession({
    required RecordingStatus status,
    required String sessionId,
    required RecordingPreset preset,
    required DateTime startedAt,
    int elapsedSec = 0,
    double distanceM = 0.0,
    double ascentM = 0.0,
    List<RecordedTrackPoint> points = const <RecordedTrackPoint>[],
  }) {
    return copyWith(
      status: status,
      sessionId: sessionId,
      preset: preset,
      startedAt: startedAt,
      elapsedSec: elapsedSec,
      distanceM: distanceM,
      ascentM: ascentM,
      currentAltitudeM: points.isNotEmpty ? points.last.ele : null,
      points: points,
      recoveredSession: null,
      errorMessage: null,
    );
  }

  /// Resets live recording fields back to idle while preserving preset & pending uploads.
  RecordingState clearedToIdle() {
    return copyWith(
      status: RecordingStatus.idle,
      sessionId: null,
      startedAt: null,
      elapsedSec: 0,
      distanceM: 0.0,
      ascentM: 0.0,
      currentAltitudeM: null,
      points: const <RecordedTrackPoint>[],
    );
  }
}

/// Pure reducer applying a [RecorderServiceEvent] to [current] if the session ID matches.
RecordingState reduceRecorderEvent(
  RecordingState current,
  RecorderServiceEvent event,
) {
  return switch (event) {
    RecorderPointEvent() when event.sessionId == current.sessionId =>
      current.copyWith(
        distanceM: event.distanceM,
        ascentM: event.ascentM,
        elapsedSec: event.elapsedSec,
        currentAltitudeM: event.point.ele ?? current.currentAltitudeM,
        points: <RecordedTrackPoint>[...current.points, event.point],
      ),
    RecorderTickEvent() when event.sessionId == current.sessionId =>
      current.copyWith(
        elapsedSec: event.elapsedSec,
        distanceM: event.distanceM,
        ascentM: event.ascentM,
        status: event.isPaused
            ? RecordingStatus.paused
            : RecordingStatus.recording,
      ),
    RecorderStatusEvent() when event.sessionId == current.sessionId =>
      current.copyWith(
        status: event.isPaused
            ? RecordingStatus.paused
            : RecordingStatus.recording,
        elapsedSec: event.elapsedSec,
      ),
    _ => current,
  };
}
