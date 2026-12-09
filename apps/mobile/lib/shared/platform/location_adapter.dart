import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Normalized runtime location permission state across Android and iOS.
enum LocationPermissionState {
  unknown,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

/// Immutable GPS fix merged with optional magnetometer compass heading.
@immutable
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.headingDegrees,
    this.altitudeMeters,
    this.speedMps,
    this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? headingDegrees;
  final double? altitudeMeters;
  final double? speedMps;
  final DateTime? timestamp;

  LocationFix copyWith({
    double? latitude,
    double? longitude,
    double? accuracyMeters,
    double? headingDegrees,
    double? altitudeMeters,
    double? speedMps,
    DateTime? timestamp,
  }) {
    return LocationFix(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracyMeters: accuracyMeters ?? this.accuracyMeters,
      headingDegrees: headingDegrees ?? this.headingDegrees,
      altitudeMeters: altitudeMeters ?? this.altitudeMeters,
      speedMps: speedMps ?? this.speedMps,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

/// Platform-agnostic location + compass service injected via Riverpod.
abstract interface class LocationAdapter {
  Future<LocationPermissionState> checkPermission();

  Future<LocationPermissionState> requestPermission();

  Future<LocationFix?> getCurrentFix();

  /// Broadcast stream combining live GPS positions with compass heading updates.
  Stream<LocationFix> watchFixes();

  /// Separate heading stream (degrees clockwise from north, 0..360) for compass needle UI.
  Stream<double> watchHeading();

  Future<bool> openLocationSettings();

  Future<bool> openAppSettings();
}

final locationAdapterProvider = Provider<LocationAdapter>((ref) {
  return GeolocatorCompassLocationAdapter();
});

/// Production adapter backed by `geolocator` and `flutter_compass`.
class GeolocatorCompassLocationAdapter implements LocationAdapter {
  @override
  Future<LocationPermissionState> checkPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionState.serviceDisabled;
    }
    return _mapPermission(await Geolocator.checkPermission());
  }

  @override
  Future<LocationPermissionState> requestPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionState.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return _mapPermission(permission);
  }

  @override
  Future<LocationFix?> getCurrentFix() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return _positionToFix(pos, null);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      return last == null ? null : _positionToFix(last, null);
    }
  }

  @override
  Stream<LocationFix> watchFixes() {
    late final StreamController<LocationFix> controller;
    StreamSubscription<Position>? posSub;
    StreamSubscription<CompassEvent>? compassSub;
    LocationFix? lastFix;
    double? lastCompassHeading;

    controller = StreamController<LocationFix>.broadcast(
      onListen: () {
        posSub =
            Geolocator.getPositionStream(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: 2,
              ),
            ).listen((pos) {
              final fix = _positionToFix(pos, lastCompassHeading);
              lastFix = fix;
              controller.add(fix);
            }, onError: (_) {});

        final compassStream = FlutterCompass.events;
        if (compassStream != null) {
          compassSub = compassStream.listen((event) {
            final normalized = normalizeHeading(event.heading);
            if (normalized == null) return;
            lastCompassHeading = normalized;
            final current = lastFix;
            if (current != null) {
              final updated = current.copyWith(headingDegrees: normalized);
              lastFix = updated;
              controller.add(updated);
            }
          }, onError: (_) {});
        }
      },
      onCancel: () async {
        await posSub?.cancel();
        await compassSub?.cancel();
        posSub = null;
        compassSub = null;
      },
    );

    return controller.stream;
  }

  @override
  Stream<double> watchHeading() {
    final stream = FlutterCompass.events;
    if (stream == null) {
      return const Stream<double>.empty();
    }
    return stream
        .map((event) => normalizeHeading(event.heading))
        .where((heading) => heading != null)
        .cast<double>();
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  LocationPermissionState _mapPermission(LocationPermission perm) {
    return switch (perm) {
      LocationPermission.always ||
      LocationPermission.whileInUse => LocationPermissionState.granted,
      LocationPermission.denied => LocationPermissionState.denied,
      LocationPermission.deniedForever => LocationPermissionState.deniedForever,
      LocationPermission.unableToDetermine => LocationPermissionState.unknown,
    };
  }

  LocationFix _positionToFix(Position pos, double? compassHeading) {
    final gpsHeading = pos.heading >= 0 && pos.heading.isFinite && pos.speed > 1
        ? normalizeHeading(pos.heading)
        : null;
    return LocationFix(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracyMeters: pos.accuracy.isFinite ? pos.accuracy : null,
      headingDegrees: compassHeading ?? gpsHeading,
      altitudeMeters: pos.altitude.isFinite ? pos.altitude : null,
      speedMps: pos.speed.isFinite ? pos.speed : null,
      timestamp: pos.timestamp,
    );
  }
}

/// Normalizes an arbitrary degree angle into `[0, 360)` or returns null if invalid.
double? normalizeHeading(double? raw) {
  if (raw == null || !raw.isFinite) return null;
  final normalized = raw % 360;
  return normalized < 0 ? normalized + 360 : normalized;
}
