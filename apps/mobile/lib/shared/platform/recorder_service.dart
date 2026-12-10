import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../geo/gps_track_filter.dart';
import 'in_process_recorder_service.dart';
import 'location_adapter.dart';
import 'recorder_contract.dart';
import 'recorder_task_handler.dart';

export 'recorder_contract.dart';

final recorderServiceProvider = Provider<RecorderService>((ref) {
  final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (isAndroid) {
    final service = AndroidForegroundRecorderService();
    ref.onDispose(service.dispose);
    return service;
  }
  final fallback = InProcessRecorderService(ref.watch(locationAdapterProvider));
  ref.onDispose(fallback.dispose);
  return fallback;
});

/// Production Android Foreground Service recorder backed by `flutter_foreground_task`.
class AndroidForegroundRecorderService implements RecorderService {
  AndroidForegroundRecorderService({MethodChannel? fieldChannel})
    : _fieldChannel =
          fieldChannel ??
          const MethodChannel('org.ridge.mobile/field_platform') {
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
  }

  final MethodChannel _fieldChannel;
  final StreamController<RecorderServiceEvent> _events =
      StreamController<RecorderServiceEvent>.broadcast();
  bool _initialized = false;

  @override
  Stream<RecorderServiceEvent> get events => _events.stream;

  void _ensureInit() {
    if (_initialized) return;
    _initialized = true;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ridge_gps_recording',
        channelName: 'Nagrywanie śladu GPS',
        channelDescription: 'Aktywne rejestrowanie trasy GPS w tle',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(1000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
  }

  @override
  Future<bool> isRunning() => FlutterForegroundTask.isRunningService;

  @override
  Future<RecorderPermissionsSnapshot> checkPermissions() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    final perm = serviceEnabled
        ? await Geolocator.checkPermission()
        : LocationPermission.denied;
    final fg =
        serviceEnabled &&
        (perm == LocationPermission.whileInUse ||
            perm == LocationPermission.always);
    final bg = perm == LocationPermission.always || await _hasBgPermission();
    final notif =
        await FlutterForegroundTask.checkNotificationPermission() ==
        NotificationPermission.granted;
    final battery = await FlutterForegroundTask.isIgnoringBatteryOptimizations;

    return RecorderPermissionsSnapshot(
      foregroundLocation: fg,
      backgroundLocation: bg,
      notifications: notif,
      ignoringBatteryOptimizations: battery,
    );
  }

  @override
  Future<bool> requestForegroundLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return false;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return false;
    }
    return perm == LocationPermission.whileInUse ||
        perm == LocationPermission.always;
  }

  @override
  Future<bool> requestBackgroundLocation() async {
    try {
      final granted = await _fieldChannel.invokeMethod<bool>(
        'requestBackgroundLocationPermission',
      );
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestNotifications() async {
    final status = await FlutterForegroundTask.requestNotificationPermission();
    return status == NotificationPermission.granted;
  }

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async {
    final ok = await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    if (!ok) {
      await openBatteryOptimizationSettings();
    }
    return FlutterForegroundTask.isIgnoringBatteryOptimizations;
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _fieldChannel.invokeMethod<bool>('openBatteryOptimizationSettings');
    } catch (_) {
      await FlutterForegroundTask.openIgnoreBatteryOptimizationSettings();
    }
  }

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
    _ensureInit();
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.sessionId,
      value: sessionId,
    );
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.preset,
      value: preset.wireValue,
    );
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.distanceM,
      value: initialDistanceM,
    );
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.ascentM,
      value: initialAscentM,
    );
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.elapsedSec,
      value: initialElapsedSec,
    );
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.nextSeq,
      value: initialSeq,
    );
    await FlutterForegroundTask.saveData(
      key: RecorderTaskKeys.isPaused,
      value: startPaused,
    );

    final km = (initialDistanceM / 1000.0).toStringAsFixed(2);
    final elapsed = formatElapsedHms(initialElapsedSec);
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.restartService();
      return;
    }

    await FlutterForegroundTask.startService(
      serviceId: 4041,
      serviceTypes: const <ForegroundServiceTypes>[
        ForegroundServiceTypes.location,
      ],
      notificationTitle: startPaused
          ? 'Nagrywanie wstrzymane'
          : 'Nagrywanie śladu GPS',
      notificationText: '$km km · $elapsed',
      notificationButtons: <NotificationButton>[
        NotificationButton(
          id: RecorderTaskKeys.togglePauseButtonId,
          text: startPaused ? 'Wznów' : 'Pauza',
        ),
      ],
      callback: ridgeRecorderTaskCallback,
    );
  }

  @override
  Future<void> pause() async {
    FlutterForegroundTask.sendDataToTask(const <String, Object>{
      'cmd': 'pause',
    });
  }

  @override
  Future<void> resume() async {
    FlutterForegroundTask.sendDataToTask(const <String, Object>{
      'cmd': 'resume',
    });
  }

  @override
  Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  Future<bool> _hasBgPermission() async {
    try {
      return (await _fieldChannel.invokeMethod<bool>(
            'hasBackgroundLocationPermission',
          )) ??
          false;
    } catch (_) {
      return false;
    }
  }

  void _onTaskData(Object raw) {
    if (raw is! Map || _events.isClosed) return;
    final type = raw['type']?.toString();
    final sid = raw['sessionId']?.toString() ?? '';
    if (sid.isEmpty) return;

    switch (type) {
      case 'point':
        final seq = (raw['seq'] as num?)?.toInt();
        final lat = (raw['lat'] as num?)?.toDouble();
        final lon = (raw['lon'] as num?)?.toDouble();
        final ts = (raw['timestampSec'] as num?)?.toInt();
        if (seq == null || lat == null || lon == null || ts == null) return;
        _events.add(
          RecorderPointEvent(
            sessionId: sid,
            point: RecordedTrackPoint(
              seq: seq,
              lat: lat,
              lon: lon,
              ele: (raw['ele'] as num?)?.toDouble(),
              accuracyM: (raw['accuracyM'] as num?)?.toDouble(),
              timestampSec: ts,
            ),
            distanceM: (raw['distanceM'] as num?)?.toDouble() ?? 0.0,
            ascentM: (raw['ascentM'] as num?)?.toDouble() ?? 0.0,
            elapsedSec: (raw['elapsedSec'] as num?)?.toInt() ?? 0,
            persistedByService: true,
          ),
        );
      case 'tick':
        _events.add(
          RecorderTickEvent(
            sessionId: sid,
            elapsedSec: (raw['elapsedSec'] as num?)?.toInt() ?? 0,
            distanceM: (raw['distanceM'] as num?)?.toDouble() ?? 0.0,
            ascentM: (raw['ascentM'] as num?)?.toDouble() ?? 0.0,
            isPaused: raw['isPaused'] == true,
          ),
        );
      case 'status':
        _events.add(
          RecorderStatusEvent(
            sessionId: sid,
            isPaused: raw['isPaused'] == true,
            elapsedSec: (raw['elapsedSec'] as num?)?.toInt() ?? 0,
          ),
        );
    }
  }

  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    unawaited(_events.close());
  }
}
