import 'dart:async';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import '../db/app_database.dart';
import '../db/daos/recordings_dao.dart';
import '../geo/gps_track_filter.dart';

/// Shared keys for foreground service isolate configuration and IPC payloads.
abstract final class RecorderTaskKeys {
  static const String sessionId = 'ridge_rec_session_id';
  static const String preset = 'ridge_rec_preset';
  static const String distanceM = 'ridge_rec_distance_m';
  static const String ascentM = 'ridge_rec_ascent_m';
  static const String elapsedSec = 'ridge_rec_elapsed_sec';
  static const String nextSeq = 'ridge_rec_next_seq';
  static const String isPaused = 'ridge_rec_is_paused';
  static const String togglePauseButtonId = 'ridge_toggle_pause';
}

/// Top-level entry point invoked by Android's `ForegroundService` background isolate.
@pragma('vm:entry-point')
void ridgeRecorderTaskCallback() {
  FlutterForegroundTask.setTaskHandler(RidgeRecorderTaskHandler());
}

/// Background isolate handler collecting filtered GPS fixes, persisting every point
/// into WAL-mode Drift SQLite, and updating the persistent Android notification.
class RidgeRecorderTaskHandler extends TaskHandler {
  final GpsTrackFilter _filter = GpsTrackFilter();
  AppDatabase? _db;
  RecordingsDao? _dao;
  StreamSubscription<Position>? _posSub;

  String _sessionId = '';
  RecordingPreset _preset = RecordingPreset.balanced;
  bool _isPaused = false;
  bool _nextIsResumeGap = false;
  double _distanceM = 0.0;
  double _ascentM = 0.0;
  int _elapsedSec = 0;
  int _nextSeq = 0;
  double? _lastAltitudeM;
  RecordedTrackPoint? _lastPoint;
  DateTime? _lastTickAt;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _sessionId =
        (await FlutterForegroundTask.getData<String>(
          key: RecorderTaskKeys.sessionId,
        )) ??
        '';
    final presetRaw = await FlutterForegroundTask.getData<String>(
      key: RecorderTaskKeys.preset,
    );
    _preset = parseRecordingPreset(presetRaw);
    _distanceM =
        (await FlutterForegroundTask.getData<double>(
          key: RecorderTaskKeys.distanceM,
        )) ??
        0.0;
    _ascentM =
        (await FlutterForegroundTask.getData<double>(
          key: RecorderTaskKeys.ascentM,
        )) ??
        0.0;
    _elapsedSec =
        (await FlutterForegroundTask.getData<int>(
          key: RecorderTaskKeys.elapsedSec,
        )) ??
        0;
    _nextSeq =
        (await FlutterForegroundTask.getData<int>(
          key: RecorderTaskKeys.nextSeq,
        )) ??
        0;
    _isPaused =
        (await FlutterForegroundTask.getData<bool>(
          key: RecorderTaskKeys.isPaused,
        )) ??
        false;
    _lastTickAt = timestamp;

    if (_sessionId.isNotEmpty) {
      _db = AppDatabase.defaults();
      _dao = RecordingsDao(_db!);
      final existingPoints = await _dao!.listPoints(_sessionId);
      if (existingPoints.isNotEmpty) {
        final tail = existingPoints.last;
        _lastPoint = RecordedTrackPoint(
          seq: tail.seq,
          lat: tail.lat,
          lon: tail.lon,
          ele: tail.ele,
          accuracyM: tail.accuracyM,
          timestampSec: tail.timestampSec,
        );
        _nextSeq = tail.seq + 1;
        _lastAltitudeM = tail.ele;
        _filter.reset(lastAltitudeM: tail.ele);
        _nextIsResumeGap = true;
      }
    }

    _startPositionStream();
    _refreshNotification();
  }

  void _startPositionStream() {
    unawaited(_posSub?.cancel());
    _posSub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: _preset.minDistanceM.round(),
        intervalDuration: Duration(seconds: _preset.minIntervalSec),
      ),
    ).listen(_onPosition, onError: (_) {});
  }

  Future<void> _onPosition(Position pos) async {
    if (_isPaused || _sessionId.isEmpty) return;

    final ele = pos.altitude.isFinite ? pos.altitude : null;
    final acc = pos.accuracy.isFinite ? pos.accuracy : null;
    final tsSec = pos.timestamp.toUtc().millisecondsSinceEpoch ~/ 1000;

    final result = _filter.evaluate(
      lat: pos.latitude,
      lon: pos.longitude,
      ele: ele,
      accuracyM: acc,
      timestampSec: tsSec,
      preset: _preset,
      previousPoint: _lastPoint,
      isResumeGap: _nextIsResumeGap,
    );
    if (!result.accepted) return;

    _nextIsResumeGap = false;
    final seq = _nextSeq++;
    _distanceM += result.deltaDistanceM;
    _ascentM += result.deltaAscentM;
    if (ele != null) _lastAltitudeM = ele;

    final point = RecordedTrackPoint(
      seq: seq,
      lat: pos.latitude,
      lon: pos.longitude,
      ele: ele,
      accuracyM: acc,
      timestampSec: tsSec,
    );
    _lastPoint = point;

    try {
      await _dao?.appendPoint(
        sessionId: _sessionId,
        seq: seq,
        lat: point.lat,
        lon: point.lon,
        ele: point.ele,
        accuracyM: point.accuracyM,
        timestampSec: point.timestampSec,
        elapsedSec: _elapsedSec,
        distanceM: _distanceM,
        ascentM: _ascentM,
      );
    } catch (_) {}

    FlutterForegroundTask.sendDataToMain(<String, Object?>{
      'type': 'point',
      'sessionId': _sessionId,
      'seq': point.seq,
      'lat': point.lat,
      'lon': point.lon,
      'ele': point.ele,
      'accuracyM': point.accuracyM,
      'timestampSec': point.timestampSec,
      'distanceM': _distanceM,
      'ascentM': _ascentM,
      'elapsedSec': _elapsedSec,
    });
    _refreshNotification();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    final prev = _lastTickAt;
    _lastTickAt = timestamp;
    if (!_isPaused && prev != null) {
      final deltaSec = timestamp.difference(prev).inSeconds;
      if (deltaSec > 0 && deltaSec <= 30) {
        _elapsedSec += deltaSec;
      } else if (deltaSec > 30) {
        _elapsedSec += 1;
      }
      if (_elapsedSec % 10 == 0 && _sessionId.isNotEmpty) {
        unawaited(
          _dao?.updateSessionProgress(
            sessionId: _sessionId,
            elapsedSec: _elapsedSec,
            distanceM: _distanceM,
            ascentM: _ascentM,
          ),
        );
      }
      FlutterForegroundTask.sendDataToMain(<String, Object?>{
        'type': 'tick',
        'sessionId': _sessionId,
        'elapsedSec': _elapsedSec,
        'distanceM': _distanceM,
        'ascentM': _ascentM,
        'isPaused': _isPaused,
      });
      _refreshNotification();
    }
  }

  @override
  void onReceiveData(Object data) {
    if (data is! Map) return;
    final cmd = data['cmd']?.toString();
    if (cmd == 'pause') {
      _setPaused(true);
    } else if (cmd == 'resume') {
      _setPaused(false);
    }
  }

  @override
  void onNotificationButtonPressed(String id) {
    if (id == RecorderTaskKeys.togglePauseButtonId) {
      _setPaused(!_isPaused);
    }
  }

  void _setPaused(bool paused) {
    if (_isPaused == paused) return;
    _isPaused = paused;
    if (!paused) {
      _nextIsResumeGap = true;
      _lastTickAt = DateTime.now();
    }
    if (_sessionId.isNotEmpty) {
      unawaited(
        _dao?.updateSessionProgress(
          sessionId: _sessionId,
          status: paused ? 'paused' : 'recording',
          elapsedSec: _elapsedSec,
          distanceM: _distanceM,
          ascentM: _ascentM,
        ),
      );
    }
    FlutterForegroundTask.sendDataToMain(<String, Object?>{
      'type': 'status',
      'sessionId': _sessionId,
      'isPaused': _isPaused,
      'elapsedSec': _elapsedSec,
    });
    _refreshNotification();
  }

  void _refreshNotification() {
    final km = (_distanceM / 1000.0).toStringAsFixed(2);
    final elapsed = formatElapsedHms(_elapsedSec);
    final alt = _lastAltitudeM != null ? ' · ${_lastAltitudeM!.round()} m' : '';
    final title = _isPaused ? 'Nagrywanie wstrzymane' : 'Nagrywanie śladu GPS';
    final text = '$km km · $elapsed$alt';
    final buttonText = _isPaused ? 'Wznów' : 'Pauza';

    unawaited(
      FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: text,
        notificationButtons: <NotificationButton>[
          NotificationButton(
            id: RecorderTaskKeys.togglePauseButtonId,
            text: buttonText,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _posSub?.cancel();
    _posSub = null;
    await _db?.close();
    _db = null;
    _dao = null;
  }
}
