import 'package:flutter/foundation.dart';

import '../geo/gps_track_filter.dart';

/// Permission snapshot surfaced to the guided Android recording permission flow.
@immutable
class RecorderPermissionsSnapshot {
  const RecorderPermissionsSnapshot({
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

  bool get canStart => foregroundLocation;
}

/// Events streamed from the active background recorder to `GpsRecorderController`.
sealed class RecorderServiceEvent {
  const RecorderServiceEvent();
}

final class RecorderPointEvent extends RecorderServiceEvent {
  const RecorderPointEvent({
    required this.sessionId,
    required this.point,
    required this.distanceM,
    required this.ascentM,
    required this.elapsedSec,
    required this.persistedByService,
  });

  final String sessionId;
  final RecordedTrackPoint point;
  final double distanceM;
  final double ascentM;
  final int elapsedSec;
  final bool persistedByService;
}

final class RecorderTickEvent extends RecorderServiceEvent {
  const RecorderTickEvent({
    required this.sessionId,
    required this.elapsedSec,
    required this.distanceM,
    required this.ascentM,
    required this.isPaused,
  });

  final String sessionId;
  final int elapsedSec;
  final double distanceM;
  final double ascentM;
  final bool isPaused;
}

final class RecorderStatusEvent extends RecorderServiceEvent {
  const RecorderStatusEvent({
    required this.sessionId,
    required this.isPaused,
    required this.elapsedSec,
  });

  final String sessionId;
  final bool isPaused;
  final int elapsedSec;
}

/// Platform-neutral background GPS recording contract.
///
/// Android uses `flutter_foreground_task` (`android:foregroundServiceType="location"`).
/// Future iOS builds can swap in a `CLLocationManager` (`allowsBackgroundLocationUpdates`)
/// implementation behind this exact interface without touching controllers or UI.
abstract interface class RecorderService {
  Stream<RecorderServiceEvent> get events;

  Future<bool> isRunning();

  Future<RecorderPermissionsSnapshot> checkPermissions();

  Future<bool> requestForegroundLocation();

  Future<bool> requestBackgroundLocation();

  Future<bool> requestNotifications();

  Future<bool> requestIgnoreBatteryOptimizations();

  Future<void> openBatteryOptimizationSettings();

  Future<void> start({
    required String sessionId,
    required RecordingPreset preset,
    required double initialDistanceM,
    required double initialAscentM,
    required int initialElapsedSec,
    required int initialSeq,
    bool startPaused = false,
  });

  Future<void> pause();

  Future<void> resume();

  Future<void> stop();
}
