import 'dart:async';

import '../geo/gps_track_filter.dart';
import 'location_adapter.dart';
import 'recorder_contract.dart';

/// Non-Android fallback (desktop tests & iOS MVP hook point before native
/// `CLLocationManager` `allowsBackgroundLocationUpdates` wiring).
class InProcessRecorderService implements RecorderService {
  InProcessRecorderService(this._locationAdapter);

  final LocationAdapter _locationAdapter;
  final GpsTrackFilter _filter = GpsTrackFilter();
  final StreamController<RecorderServiceEvent> _events =
      StreamController<RecorderServiceEvent>.broadcast();

  StreamSubscription<LocationFix>? _fixSub;
  Timer? _tickTimer;
  String? _sessionId;
  RecordingPreset _preset = RecordingPreset.balanced;
  bool _isPaused = false;
  bool _nextIsResumeGap = false;
  double _distanceM = 0;
  double _ascentM = 0;
  int _elapsedSec = 0;
  int _nextSeq = 0;
  RecordedTrackPoint? _lastPoint;

  @override
  Stream<RecorderServiceEvent> get events => _events.stream;

  @override
  Future<bool> isRunning() async => _sessionId != null;

  @override
  Future<RecorderPermissionsSnapshot> checkPermissions() async {
    final perm = await _locationAdapter.checkPermission();
    final granted = perm == LocationPermissionState.granted;
    return RecorderPermissionsSnapshot(
      foregroundLocation: granted,
      backgroundLocation: granted,
      notifications: true,
      ignoringBatteryOptimizations: true,
    );
  }

  @override
  Future<bool> requestForegroundLocation() async =>
      await _locationAdapter.requestPermission() ==
      LocationPermissionState.granted;

  @override
  Future<bool> requestBackgroundLocation() => requestForegroundLocation();

  @override
  Future<bool> requestNotifications() async => true;

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async => true;

  @override
  Future<void> openBatteryOptimizationSettings() async {}

  @override
  Future<void> start({
    required String sessionId,
    required RecordingPreset preset,
    required double initialDistanceM,
    required double initialAscentM,
    required int initialElapsedSec,
    required int initialSeq,
    bool startPaused = false,
  }) async {
    await stop();
    _sessionId = sessionId;
    _preset = preset;
    _distanceM = initialDistanceM;
    _ascentM = initialAscentM;
    _elapsedSec = initialElapsedSec;
    _nextSeq = initialSeq;
    _isPaused = startPaused;
    _nextIsResumeGap = initialSeq > 0;
    _lastPoint = null;
    _filter.reset();

    _fixSub = _locationAdapter.watchFixes().listen(_onFix, onError: (_) {});
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isPaused || _sessionId == null || _events.isClosed) return;
      _elapsedSec++;
      _events.add(
        RecorderTickEvent(
          sessionId: _sessionId!,
          elapsedSec: _elapsedSec,
          distanceM: _distanceM,
          ascentM: _ascentM,
          isPaused: false,
        ),
      );
    });
  }

  void _onFix(LocationFix fix) {
    final sid = _sessionId;
    if (sid == null || _isPaused || _events.isClosed) return;
    final ts =
        (fix.timestamp ?? DateTime.now()).toUtc().millisecondsSinceEpoch ~/
        1000;
    final res = _filter.evaluate(
      lat: fix.latitude,
      lon: fix.longitude,
      ele: fix.altitudeMeters,
      accuracyM: fix.accuracyMeters,
      timestampSec: ts,
      preset: _preset,
      previousPoint: _lastPoint,
      isResumeGap: _nextIsResumeGap,
    );
    if (!res.accepted) return;
    _nextIsResumeGap = false;
    _distanceM += res.deltaDistanceM;
    _ascentM += res.deltaAscentM;
    final pt = RecordedTrackPoint(
      seq: _nextSeq++,
      lat: fix.latitude,
      lon: fix.longitude,
      ele: fix.altitudeMeters,
      accuracyM: fix.accuracyMeters,
      timestampSec: ts,
    );
    _lastPoint = pt;
    _events.add(
      RecorderPointEvent(
        sessionId: sid,
        point: pt,
        distanceM: _distanceM,
        ascentM: _ascentM,
        elapsedSec: _elapsedSec,
        persistedByService: false,
      ),
    );
  }

  @override
  Future<void> pause() async {
    _isPaused = true;
    final sid = _sessionId;
    if (sid != null && !_events.isClosed) {
      _events.add(
        RecorderStatusEvent(
          sessionId: sid,
          isPaused: true,
          elapsedSec: _elapsedSec,
        ),
      );
    }
  }

  @override
  Future<void> resume() async {
    _isPaused = false;
    _nextIsResumeGap = true;
    final sid = _sessionId;
    if (sid != null && !_events.isClosed) {
      _events.add(
        RecorderStatusEvent(
          sessionId: sid,
          isPaused: false,
          elapsedSec: _elapsedSec,
        ),
      );
    }
  }

  @override
  Future<void> stop() async {
    await _fixSub?.cancel();
    _fixSub = null;
    _tickTimer?.cancel();
    _tickTimer = null;
    _sessionId = null;
  }

  void dispose() {
    unawaited(stop());
    unawaited(_events.close());
  }
}
